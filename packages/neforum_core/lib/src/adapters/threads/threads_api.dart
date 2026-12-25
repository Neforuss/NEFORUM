import '../../auth/oauth2_pkce.dart';
import '../../http/neforum_http.dart';
import '../../model/publish_result.dart';
import '../../util/logger.dart';
import '../platform_adapter.dart';

/// Host of the Threads Graph API (`graph.threads.com` is an alias since
/// 2025-06-06; both work).
const String threadsGraphHost = 'graph.threads.net';

/// Version path segment used for every Graph call except the token
/// endpoints, which are unversioned.
const String threadsApiVersion = 'v1.0';

/// Waits for [duration]. Injectable so tests do not sleep.
typedef ThreadsDelay = Future<void> Function(Duration duration);

Future<void> threadsDefaultDelay(Duration d) => Future<void>.delayed(d);

/// Waits between container-status checks. Meta recommends waiting about
/// 30 s before publishing media and polling no more than once per minute for
/// at most five minutes; the first short waits catch the common case of an
/// image that finishes within seconds. The total is 300 s.
const List<Duration> threadsPollDelays = [
  Duration(seconds: 10),
  Duration(seconds: 20),
  Duration(seconds: 30),
  Duration(seconds: 60),
  Duration(seconds: 60),
  Duration(seconds: 60),
  Duration(seconds: 60),
];

/// Status-check schedule for text containers. Meta usually reports them
/// FINISHED at once (one GET, no wait), so the first waits are short before
/// falling back to the media schedule.
const List<Duration> threadsTextPollDelays = [Duration(seconds: 2), Duration(seconds: 5), ...threadsPollDelays];

/// Waits before trying a call again that Meta refused with "media not found"
/// (code 24, subcode 4279009): the container, or the post a reply points at,
/// is not visible to that endpoint yet, even if its status said FINISHED.
const List<Duration> threadsNotFoundRetryDelays = [Duration(seconds: 3), Duration(seconds: 10), Duration(seconds: 30)];

/// Status of a Threads media container (`GET /{container-id}?fields=status,error_message`).
class ThreadsContainerStatus {
  const ThreadsContainerStatus(this.status, this.errorMessage);

  /// EXPIRED, ERROR, FINISHED, IN_PROGRESS or PUBLISHED.
  final String status;
  final String? errorMessage;

  bool get isReady => status == 'FINISHED' || status == 'PUBLISHED';
}

/// Thin typed wrapper over the Threads Graph endpoints NEFORUM uses.
///
/// Every failing call is converted into an [AdapterException] carrying a
/// [PublishError] refined from Meta's error body.
class ThreadsApi {
  ThreadsApi(this._http, this._accessToken, {ThreadsDelay delay = threadsDefaultDelay, Logger? log})
      : _delay = delay,
        _log = log ?? Logger('threads');

  final NeforumHttp _http;
  final String _accessToken;
  final ThreadsDelay _delay;
  final Logger _log;

  static Uri graphUri(String path, [Map<String, String>? query]) =>
      Uri.https(threadsGraphHost, '/$threadsApiVersion/$path', query);

  /// `GET /v1.0/me?fields=id,username,threads_profile_picture_url`.
  Future<Map<String, dynamic>> me() async {
    final res = await _guard('Reading your Threads profile', () => _http.get(graphUri('me', {
          'fields': 'id,username,threads_profile_picture_url',
          'access_token': _accessToken,
        })));
    return res.jsonMap;
  }

  /// `POST /v1.0/{user-id}/threads` → container id. A "media not found"
  /// answer (typically a reply whose `reply_to_id` was published seconds
  /// ago) is retried on [threadsNotFoundRetryDelays]; a refused create
  /// leaves nothing behind, so trying again is safe.
  Future<String> createContainer(String userId, Map<String, String> params,
      {void Function(String message)? onWait}) async {
    final res = await _retryNotFound('Creating the Threads post',
        () => _http.postForm(graphUri('$userId/threads'), {...params, 'access_token': _accessToken}),
        onWait: onWait);
    return _idOf(res, 'container');
  }

  /// `POST /v1.0/{user-id}/threads_publish` → published media id.
  ///
  /// When Meta answers "media not found" (code 24, subcode 4279009) the
  /// container is not visible to the publish endpoint yet: NEFORUM waits on
  /// [threadsNotFoundRetryDelays], re-checks the container's status and tries
  /// again. Publishing the same `creation_id` again is safe (Meta publishes it
  /// once or refuses), and only an explicit refusal is retried, never a
  /// dropped connection.
  Future<String> publishContainer(String userId, String creationId, {void Function(String message)? onWait}) async {
    final res = await _retryNotFound(
        'Publishing the Threads post',
        () => _http.postForm(graphUri('$userId/threads_publish'), {
              'creation_id': creationId,
              'access_token': _accessToken,
            }),
        onWait: onWait,
        beforeRetry: () => _checkBeforeRepublish(creationId));
    return _idOf(res, 'post');
  }

  static const String _statusContext = 'Checking the Threads post status';

  /// `GET /v1.0/{container-id}?fields=status,error_message`.
  Future<ThreadsContainerStatus> status(String containerId) async =>
      _statusOf(await _guard(_statusContext, () => _statusRequest(containerId)));

  Future<NeforumResponse> _statusRequest(String containerId) =>
      _http.get(graphUri(containerId, {'fields': 'status,error_message', 'access_token': _accessToken}));

  static ThreadsContainerStatus _statusOf(NeforumResponse res) {
    final j = res.jsonMap;
    return ThreadsContainerStatus((j['status'] as String?) ?? 'IN_PROGRESS', j['error_message'] as String?);
  }

  /// Like [status], but `null` when Meta answers that the container does not
  /// exist (yet): it was created moments ago, so that is propagation delay.
  Future<ThreadsContainerStatus?> _statusOrNull(String containerId) async {
    try {
      return _statusOf(await _statusRequest(containerId));
    } on HttpFailure catch (f) {
      if (!threadsMediaNotFound(f)) throw AdapterException(threadsErrorFrom(f, context: _statusContext));
      _log.debug('Threads does not see container $containerId yet');
      return null;
    }
  }

  /// Polls [containerId] until Meta reports it ready to publish (FINISHED),
  /// checking once before the first wait. [delays] is the schedule
  /// ([threadsPollDelays] for media, [threadsTextPollDelays] for text) and
  /// [what] names the content in progress messages.
  Future<void> waitUntilReady(String containerId,
      {void Function(String message)? onWait,
      String? mediaUrl,
      List<Duration> delays = threadsPollDelays,
      String what = 'the media'}) async {
    for (var i = 0;; i++) {
      final st = await _statusOrNull(containerId);
      if (st != null && st.isReady) return;
      if (st != null) _throwIfFailed(st, mediaUrl: mediaUrl);
      if (i >= delays.length) {
        final total = delays.fold<int>(0, (a, d) => a + d.inSeconds);
        final took = total >= 120 ? '${total ~/ 60} minutes' : '$total seconds';
        throw AdapterException(PublishError.network('Threads is still processing $what after $took; try again later'));
      }
      final wait = delays[i];
      onWait?.call('Threads is processing $what (waiting ${wait.inSeconds}s)');
      await _delay(wait);
    }
  }

  static void _throwIfFailed(ThreadsContainerStatus st, {String? mediaUrl}) {
    if (st.status == 'ERROR') throw AdapterException(containerError(st.errorMessage, mediaUrl: mediaUrl));
    if (st.status == 'EXPIRED') {
      throw const AdapterException(
          PublishError.platform('The Threads media container expired before it could be published', retryable: true));
    }
  }

  /// Between publish attempts: surfaces a container that failed or expired
  /// meanwhile. A container that turns out PUBLISHED went live although Meta
  /// answered with an error, so its post id is unknown; that error is not
  /// retryable, because retrying the whole post would create a duplicate.
  Future<void> _checkBeforeRepublish(String containerId) async {
    final st = await _statusOrNull(containerId);
    if (st == null) return;
    if (st.status == 'PUBLISHED') {
      throw const AdapterException(PublishError.platform(
          'Publishing the Threads post: Threads says the post went live but did not return its id. Check your '
          'Threads profile before posting it again.'));
    }
    _throwIfFailed(st);
  }

  /// Runs [call]; when Meta answers "media not found" it waits on
  /// [threadsNotFoundRetryDelays], runs [beforeRetry] and tries again. Other
  /// failures, and the last "not found", are thrown as [AdapterException].
  Future<NeforumResponse> _retryNotFound(String context, Future<NeforumResponse> Function() call,
      {void Function(String message)? onWait, Future<void> Function()? beforeRetry}) async {
    for (var attempt = 0;; attempt++) {
      try {
        return await call();
      } on HttpFailure catch (f) {
        if (!threadsMediaNotFound(f) || attempt >= threadsNotFoundRetryDelays.length) {
          throw AdapterException(threadsErrorFrom(f, context: context));
        }
        final wait = threadsNotFoundRetryDelays[attempt];
        _log.warn('$context: Threads reported the media as not found; trying again in ${wait.inSeconds}s');
        onWait?.call('Threads is still preparing the post (trying again in ${wait.inSeconds}s)');
        await _delay(wait);
        await beforeRetry?.call();
      }
    }
  }

  /// `GET /v1.0/{media-id}?fields=permalink`; best effort, `null` on failure.
  Future<String?> permalink(String mediaId) async {
    try {
      final res = await _http.get(graphUri(mediaId, {'fields': 'permalink', 'access_token': _accessToken}),
          throwOnError: false);
      if (!res.ok) return null;
      return res.jsonMap['permalink'] as String?;
    } on Exception catch (e) {
      _log.debug('Could not read Threads permalink (${e.runtimeType})');
      return null;
    }
  }

  Future<NeforumResponse> _guard(String context, Future<NeforumResponse> Function() call) async {
    try {
      return await call();
    } on HttpFailure catch (f) {
      throw AdapterException(threadsErrorFrom(f, context: context));
    }
  }

  static String _idOf(NeforumResponse res, String what) {
    final id = res.jsonMap['id'];
    if (id == null) {
      throw AdapterException(PublishError.platform('Threads returned no $what id', raw: res.body));
    }
    return '$id';
  }

  // ---- tokens ------------------------------------------------------------

  /// `GET /access_token?grant_type=th_exchange_token` → 60-day token.
  static Future<OAuthTokens> exchangeForLongLived(NeforumHttp http,
      {required String clientSecret, required String shortLivedToken, required DateTime now}) async {
    final res = await http.get(Uri.https(threadsGraphHost, '/access_token', {
      'grant_type': 'th_exchange_token',
      'client_secret': clientSecret,
      'access_token': shortLivedToken,
    }));
    return _tokensOf(res, now);
  }

  /// `GET /refresh_access_token?grant_type=th_refresh_token` → new 60-day token.
  static Future<OAuthTokens> refreshLongLived(NeforumHttp http,
      {required String longLivedToken, required DateTime now}) async {
    final res = await http.get(Uri.https(threadsGraphHost, '/refresh_access_token', {
      'grant_type': 'th_refresh_token',
      'access_token': longLivedToken,
    }));
    return _tokensOf(res, now);
  }

  /// `GET /v1.0/debug_token` with [token] as both the inspected token and
  /// the caller (Threads "Debug Access Token": the caller must be a Threads
  /// tester's token for the same app, which a token the user generated for
  /// themselves is). Best effort: `null` when Meta does not answer usefully.
  static Future<ThreadsTokenInfo?> debugToken(NeforumHttp http, String token, {Logger? log}) async {
    try {
      final res = await http.get(graphUri('debug_token', {'input_token': token, 'access_token': token}),
          throwOnError: false);
      if (!res.ok) {
        log?.debug('Threads debug_token answered HTTP ${res.statusCode}');
        return null;
      }
      final data = res.jsonMap['data'];
      return data is Map ? ThreadsTokenInfo.fromJson(Map<String, dynamic>.from(data)) : null;
    } on Exception catch (e) {
      // The type only: the error's text can quote the address, token included.
      log?.debug('Threads debug_token failed (${e.runtimeType})');
      return null;
    }
  }

  static OAuthTokens _tokensOf(NeforumResponse res, DateTime now) {
    final j = res.jsonMap;
    if (j['access_token'] is! String) {
      throw AdapterException(PublishError.auth('Threads returned no access token', raw: res.body));
    }
    final t = OAuthTokens.fromTokenResponse(j, now: now);
    // Meta returns `bearer` in lower case; normalise for the header helper.
    return OAuthTokens(
      accessToken: t.accessToken,
      expiresAt: t.expiresAt,
      tokenType: 'Bearer',
      scope: t.scope,
      raw: t.raw,
    );
  }
}

/// What `debug_token` says about a Threads user access token.
class ThreadsTokenInfo {
  const ThreadsTokenInfo({required this.isValid, this.expiresAt, this.dataAccessExpiresAt, this.issuedAt, this.scopes = const [], this.userId});

  factory ThreadsTokenInfo.fromJson(Map<String, dynamic> j) {
    DateTime? time(Object? v) {
      final secs = v is int ? v : int.tryParse('${v ?? ''}');
      // Meta does not define 0; it gives NEFORUM no date either way.
      return secs == null || secs <= 0 ? null : DateTime.fromMillisecondsSinceEpoch(secs * 1000, isUtc: true);
    }

    final scopes = j['scopes'];
    return ThreadsTokenInfo(
      isValid: j['is_valid'] != false,
      expiresAt: time(j['expires_at']),
      dataAccessExpiresAt: time(j['data_access_expires_at']),
      issuedAt: time(j['issued_at']),
      scopes: scopes is List ? scopes.map((s) => '$s').toList() : const [],
      userId: j['user_id']?.toString(),
    );
  }

  final bool isValid;
  final DateTime? expiresAt;

  /// When the permission grant behind the token ends. Refreshing extends it on
  /// a public profile; Meta's pages disagree about a private one.
  final DateTime? dataAccessExpiresAt;
  final DateTime? issuedAt;

  /// Granted permissions; empty when Meta did not list them.
  final List<String> scopes;
  final String? userId;
}

/// Graph API error codes NEFORUM maps explicitly.
abstract final class ThreadsErrorCodes {
  static const unknown = 1;
  static const service = 2;
  static const appRateLimit = 4;
  static const permissionDenied = 10;
  static const userRateLimit = 17;

  /// "The requested resource does not exist"; with [mediaNotFoundSubcode]
  /// ("Media Not Found") it names a container or post Meta cannot see yet.
  static const notFound = 24;
  static const mediaNotFoundSubcode = 4279009;
  static const pageRateLimit = 32;
  static const invalidParameter = 100;
  static const sessionKey = 102;
  static const invalidToken = 190;
  static const blocked = 368;
  static const duplicate = 506;
  static const throttled = 613;
}

/// What a person is told when Threads refuses a private or under-18 profile.
/// "Starting March 22, 2027, only public 18+ profiles will be able to use the
/// Threads API" (Meta's Threads API overview).
const String threadsEligibilityMessage = 'Threads only lets apps post to public profiles of people 18 or older. '
    'Make your profile public in Threads and reconnect it, or use hand-off';

/// Profile, privacy and age wordings that only fit [threadsEligibilityMessage].
final RegExp _privateOrUnderage = RegExp(
  r'\b(?:private|non-public) (?:threads )?(?:profile|account|user)s?\b'
  r"|\b(?:profile|account|user)s?\b[^.]{0,30}\b(?:private|(?:not|isn't|aren't|be) public)\b"
  r'|\bonly public (?:threads )?(?:profile|account|user)s?\b'
  r'|\bpublic 18\b'
  r'|\bage of 18\b'
  // A person under 18, not "wait at least 18 minutes".
  r'|\b(?:you|user|profile|account|owner|person|people)s?\b[^.]{0,30}\b(?:under|below|younger than|at least|over) 18\b'
  r'(?! ?(?:seconds?|minutes?|hours?|days?|posts?|characters?|photos?|videos?|items?|files?|links?|[kmg]b|px|pixels?|%)\b)'
  r'|\b18 ?\+(?!\w)'
  r'|\b18 (?:years|(?:or|and) (?:older|over|above))\b',
  caseSensitive: false,
);

/// "This profile is not eligible". Meta could also say it of one feature, so
/// it does not count for an invalid parameter of the post.
final RegExp _ineligible = RegExp(
  r'\b(?:profile|account|user)s?\b[^.]{0,40}\b(?:not eligible|ineligible)\b'
  r'|\b(?:not eligible|ineligible)\b[^.]{0,40}\b(?:profile|account|user|threads api)\b',
  caseSensitive: false,
);

const Set<int> _busyCodes = {
  ThreadsErrorCodes.service,
  ThreadsErrorCodes.appRateLimit,
  ThreadsErrorCodes.userRateLimit,
  ThreadsErrorCodes.pageRateLimit,
  ThreadsErrorCodes.throttled,
};

/// True when Meta's own words [text] refuse a profile for being private,
/// under 18 or not eligible. Read from the words: Meta documents no error code
/// for it (checked 25 December 2026). Never for a rate limit or an outage.
bool threadsSaysNotEligible(String text, {int? code}) {
  if (_busyCodes.contains(code)) return false;
  final t = text.replaceAll('_', ' ').replaceAll('\u2019', "'");
  return _privateOrUnderage.hasMatch(t) || (code != ThreadsErrorCodes.invalidParameter && _ineligible.hasMatch(t));
}

/// True for the error [threadsErrorFrom] gives a profile that is not eligible.
bool isThreadsEligibilityError(PublishError e) => e.message.endsWith(threadsEligibilityMessage);

/// Converts an HTTP failure from the Threads Graph API into a [PublishError],
/// reading Meta's `{"error": {"message", "type", "code", "error_subcode"}}`
/// body where present.
PublishError threadsErrorFrom(HttpFailure f, {String? context}) {
  final base = f.toPublishError(context: context);
  final err = f.response.jsonMap['error'];
  if (err is! Map) return base;
  final code = _asInt(err['code']);
  final type = err['type'] as String?;
  final metaMsg = (err['error_user_msg'] as String?) ?? (err['message'] as String?) ?? '';
  final prefix = context == null ? '' : '$context: ';
  final msg = '$prefix${metaMsg.isEmpty ? 'HTTP ${f.statusCode}' : metaMsg}';
  final raw = base.raw;
  final status = f.statusCode;

  if (metaMsg.contains('LINK_LIMIT_EXCEEDED')) {
    return PublishError.validation('${prefix}Threads allows at most 5 links per post', raw: raw, statusCode: status);
  }
  // Only reaches here once [ThreadsApi] has waited and retried; nothing is
  // wrong with the post itself, so this is a retryable network-type error.
  if (threadsMediaNotFound(f)) {
    return PublishError.network(
        "${prefix}Threads hadn't finished preparing the post (it reported it as not found). NEFORUM waited and "
        'tried again; try again in a minute.',
        raw: raw,
        statusCode: status);
  }
  // Before the codes: Meta may send it as a revoked token or a missing permission.
  final words = [err['message'], err['error_user_title'], err['error_user_msg']].whereType<String>().join('. ');
  if (threadsSaysNotEligible(words, code: code)) {
    // A token that no longer works still offers Reconnect: a public profile
    // alone does not bring it back.
    final tokenGone = code == ThreadsErrorCodes.invalidToken || code == ThreadsErrorCodes.sessionKey;
    return PublishError.auth('$prefix$threadsEligibilityMessage', raw: raw, statusCode: status, notAllowed: tokenGone ? null : true);
  }
  switch (code) {
    case ThreadsErrorCodes.invalidToken:
    case ThreadsErrorCodes.sessionKey:
      // Meta revokes the tokens of private and under-18 profiles, and its
      // answer may not say why.
      return PublishError.auth(
          '${prefix}Your Threads sign-in has expired or was revoked; reconnect the account. '
          'From March 22, 2027, Threads needs a public 18+ profile',
          raw: raw, statusCode: status);
    case ThreadsErrorCodes.permissionDenied:
      return PublishError.auth(
          '${prefix}Threads refused the permission ($metaMsg). Reconnect and allow threads_content_publish',
          raw: raw, statusCode: status, notAllowed: true);
    case ThreadsErrorCodes.appRateLimit:
    case ThreadsErrorCodes.userRateLimit:
    case ThreadsErrorCodes.pageRateLimit:
    case ThreadsErrorCodes.throttled:
      return PublishError.quota('${prefix}Threads rate limit reached ($metaMsg)',
          raw: raw, statusCode: status, retryAfter: f.response.retryAfter);
    case ThreadsErrorCodes.unknown:
    case ThreadsErrorCodes.service:
      return PublishError.network(msg, raw: raw, statusCode: status, retryAfter: f.response.retryAfter);
    case ThreadsErrorCodes.blocked:
      return PublishError.platform('${prefix}Threads temporarily blocked this action ($metaMsg)',
          raw: raw, statusCode: status);
    case ThreadsErrorCodes.duplicate:
      return PublishError.validation('${prefix}Threads rejected this as a duplicate post', raw: raw, statusCode: status);
    case ThreadsErrorCodes.invalidParameter:
      return PublishError.validation(msg, raw: raw, statusCode: status);
  }
  if (code != null && code >= 200 && code < 300) {
    return PublishError.auth('${prefix}Missing Threads permission ($metaMsg); reconnect the account',
        raw: raw, statusCode: status, notAllowed: true);
  }
  if (status == 429) {
    return PublishError.quota('${prefix}Threads rate limit reached', raw: raw, statusCode: status, retryAfter: f.response.retryAfter);
  }
  if (type == 'OAuthException' && (status == 401 || status == 403)) {
    return PublishError.auth(msg, raw: raw, statusCode: status, notAllowed: base.notAllowed);
  }
  return PublishError(
    kind: base.kind,
    notAllowed: base.notAllowed,
    message: msg,
    retryable: base.retryable,
    statusCode: status,
    raw: raw,
    retryAfter: base.retryAfter,
  );
}

/// True when Meta answered "media not found" (code 24 with subcode 4279009,
/// or `error_user_title` "Media Not Found"): the container, or the post a
/// reply points at, is not visible to that endpoint yet.
bool threadsMediaNotFound(HttpFailure f) {
  final err = f.response.jsonMap['error'];
  if (err is! Map) return false;
  return (_asInt(err['code']) == ThreadsErrorCodes.notFound &&
          _asInt(err['error_subcode']) == ThreadsErrorCodes.mediaNotFoundSubcode) ||
      err['error_user_title'] == 'Media Not Found';
}

/// Maps a container `error_message` (status ERROR) onto a [PublishError].
PublishError containerError(String? errorMessage, {String? mediaUrl}) {
  final m = errorMessage ?? 'UNKNOWN';
  if (m.startsWith('FAILED_DOWNLOADING')) {
    return PublishError.configuration('Threads could not download the media${mediaUrl == null ? '' : ' from $mediaUrl'}. '
        'Check that your media host serves the file publicly over HTTPS without redirects or bot protection ($m).');
  }
  if (m.startsWith('INVALID_')) {
    return PublishError.validation('Threads rejected the media: ${_humanise(m)} ($m)');
  }
  return PublishError.platform('Threads could not process the media ($m)', retryable: m == 'UNKNOWN');
}

String _humanise(String code) => code.replaceFirst('INVALID_', '').replaceAll('_', ' ').toLowerCase();

int? _asInt(Object? v) => v is int ? v : int.tryParse('$v');
