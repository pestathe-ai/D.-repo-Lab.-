/// Indizi trovati nel README con regole fisse (nessuna IA).
class ReadmeSignals {
  final bool store; // app Android già pubblicata
  final bool browser; // gira nel browser o senza server
  final bool offline;
  final bool api;
  final bool server;
  final bool gpu;
  final bool paidKey;
  final bool desktop;

  const ReadmeSignals({
    this.store = false,
    this.browser = false,
    this.offline = false,
    this.api = false,
    this.server = false,
    this.gpu = false,
    this.paidKey = false,
    this.desktop = false,
  });

  static final _store = RegExp(
      r'play\.google\.com/store/apps|f-droid\.org/[\w/-]*packages|apt\.izzysoft\.de|\.apk\b|google play|get it on f-droid',
      caseSensitive: false);
  static final _browser = RegExp(
      r'\bpwa\b|progressive web app|runs? (entirely |completely |fully |100% )?(in|inside) (the|your) browser|client[- ]side only|no (server|backend) (needed|required)|github pages|static (web)?site',
      caseSensitive: false);
  static final _offline = RegExp(
      r'\boffline\b|local[- ]first|on[- ]device|without (an )?internet',
      caseSensitive: false);
  static final _api = RegExp(
      r'\brest(ful)? api\b|\bgraphql\b|\bopenapi\b|\bswagger\b|\bhttp api\b',
      caseSensitive: false);
  static final _server = RegExp(
      r'docker[- ]compose|docker run|\bpostgres(ql)?\b|\bmysql\b|\bmariadb\b|\bmongodb\b|\bredis\b|\bkubernetes\b|\bself[- ]host',
      caseSensitive: false);
  static final _gpu = RegExp(r'\bcuda\b|\bvram\b|nvidia (gpu|driver)|\brocm\b',
      caseSensitive: false);
  static final _key = RegExp(
      r'(openai|anthropic|gemini|google maps|stripe)[_ ]api[_ ]key',
      caseSensitive: false);
  static final _desktop = RegExp(
      r'\belectron\b|\btauri\b|\bgtk\b|\bqt[56]?\b|\.exe\b|\.dmg\b|\bappimage\b',
      caseSensitive: false);

  factory ReadmeSignals.read(String t) => ReadmeSignals(
        store: _store.hasMatch(t),
        browser: _browser.hasMatch(t),
        offline: _offline.hasMatch(t),
        api: _api.hasMatch(t),
        server: _server.hasMatch(t),
        gpu: _gpu.hasMatch(t),
        paidKey: _key.hasMatch(t),
        desktop: _desktop.hasMatch(t),
      );

  factory ReadmeSignals.fromJson(List<dynamic> l) {
    bool h(String k) => l.contains(k);
    return ReadmeSignals(
      store: h('store'),
      browser: h('browser'),
      offline: h('offline'),
      api: h('api'),
      server: h('server'),
      gpu: h('gpu'),
      paidKey: h('paidKey'),
      desktop: h('desktop'),
    );
  }

  List<String> toJson() => [
        if (store) 'store',
        if (browser) 'browser',
        if (offline) 'offline',
        if (api) 'api',
        if (server) 'server',
        if (gpu) 'gpu',
        if (paidKey) 'paidKey',
        if (desktop) 'desktop',
      ];
}
