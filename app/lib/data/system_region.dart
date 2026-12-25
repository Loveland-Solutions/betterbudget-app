// The country this computer or phone is set to, which dates follow (#107).
//
// Asked of the system itself: what Flutter hands over (`Platform.localeName`
// too, inside an app) is the first preferred language, so a Mac or Windows in
// American English set to Mongolia would read as the United States. Android
// has one setting for both, and Flutter's is it.
import 'dart:ffi';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:ffi/ffi.dart';

import '../domain/date_style.dart' show regionOf;

/// `US`, `MN`; null where the system doesn't say.
String? systemRegion() {
  String? locale;
  try {
    if (Platform.isMacOS || Platform.isIOS) locale = appleLocale();
    if (Platform.isWindows) locale = _windowsLocale();
  } on ArgumentError {
    // The system has no such call: the language's country, below.
  }
  return (locale == null ? null : regionOf(locale)) ??
      PlatformDispatcher.instance.locale.countryCode;
}

/// `en_MN`, or `en_US@rg=mnzzzz` for a language of another country's: the
/// Language & Region settings of a Mac or an iPhone.
String? appleLocale() {
  final system = DynamicLibrary.process();
  final copyCurrent = system
      .lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>(
        'CFLocaleCopyCurrent',
      );
  final identifier = system
      .lookupFunction<
        Pointer<Void> Function(Pointer<Void>),
        Pointer<Void> Function(Pointer<Void>)
      >('CFLocaleGetIdentifier');
  final getCString = system
      .lookupFunction<
        Uint8 Function(Pointer<Void>, Pointer<Utf8>, Long, Uint32),
        int Function(Pointer<Void>, Pointer<Utf8>, int, int)
      >('CFStringGetCString');
  final release = system
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('CFRelease');
  const room = 256, utf8 = 0x08000100;
  final locale = copyCurrent();
  if (locale == nullptr) return null;
  final text = calloc<Uint8>(room).cast<Utf8>();
  try {
    // The identifier belongs to the locale: it isn't released on its own.
    return getCString(identifier(locale), text, room, utf8) == 0
        ? null
        : text.toDartString();
  } finally {
    calloc.free(text);
    release(locale);
  }
}

/// `mn-MN`: Windows' Regional format, not its display language.
String? _windowsLocale() {
  final getName = DynamicLibrary.open('kernel32.dll')
      .lookupFunction<
        Int32 Function(Pointer<Utf16>, Int32),
        int Function(Pointer<Utf16>, int)
      >('GetUserDefaultLocaleName');
  const room = 85; // LOCALE_NAME_MAX_LENGTH
  final name = calloc<Uint16>(room).cast<Utf16>();
  try {
    return getName(name, room) == 0 ? null : name.toDartString();
  } finally {
    calloc.free(name);
  }
}
