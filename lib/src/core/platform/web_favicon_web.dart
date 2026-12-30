import 'dart:js_interop';

import '../settings/app_theme_style.dart';

@JS('document.querySelector')
external JSObject? _querySelector(String selectors);

@JS('document.createElement')
external JSObject _createElement(String tagName);

@JS('document.head')
external JSObject? get _documentHead;

extension type _DomElement(JSObject _) implements JSObject {
  external set href(String value);
  external set rel(String value);
  external set type(String value);
  external void appendChild(JSObject child);
}

void syncWebThemeFavicon(AppThemeStyle style) {
  final targetHref = style.webFaviconPath;
  final existing = _querySelector('link[rel="icon"]');
  if (existing != null) {
    _DomElement(existing).href = targetHref;
  } else if (_documentHead case final head?) {
    final link = _DomElement(_createElement('link'))
      ..rel = 'icon'
      ..type = 'image/png'
      ..href = targetHref;
    _DomElement(head).appendChild(link);
  }
  final apple = _querySelector('link[rel="apple-touch-icon"]');
  if (apple != null) {
    _DomElement(apple).href = targetHref;
  }
}
