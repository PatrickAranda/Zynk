import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

/// Windows Data Protection API (DPAPI): encrypts bytes so only the current
/// Windows user on this PC can decrypt them. No extra SDK components are
/// needed (crypt32.dll ships with Windows).
abstract final class WindowsDpapi {
  static const _uiForbidden = 0x1; // CRYPTPROTECT_UI_FORBIDDEN

  static final _crypt32 = DynamicLibrary.open('crypt32.dll');
  static final _kernel32 = DynamicLibrary.open('kernel32.dll');

  static final _protect = _crypt32.lookupFunction<_ProtectNative, _ProtectDart>(
    'CryptProtectData',
  );
  static final _unprotect = _crypt32
      .lookupFunction<_UnprotectNative, _UnprotectDart>('CryptUnprotectData');
  static final _localFree = _kernel32
      .lookupFunction<
        Pointer<Void> Function(Pointer<Void>),
        Pointer<Void> Function(Pointer<Void>)
      >('LocalFree');

  static Uint8List protect(Uint8List data) => _run(
    data,
    (input, output) => _protect(
      input,
      nullptr,
      nullptr,
      nullptr,
      nullptr,
      _uiForbidden,
      output,
    ),
  );

  static Uint8List unprotect(Uint8List data) => _run(
    data,
    (input, output) => _unprotect(
      input,
      nullptr,
      nullptr,
      nullptr,
      nullptr,
      _uiForbidden,
      output,
    ),
  );

  static Uint8List _run(
    Uint8List data,
    int Function(Pointer<_DataBlob> input, Pointer<_DataBlob> output) call,
  ) {
    final input = calloc<_DataBlob>();
    final output = calloc<_DataBlob>();
    final buffer = calloc<Uint8>(data.isEmpty ? 1 : data.length);
    try {
      buffer.asTypedList(data.length).setAll(0, data);
      input.ref
        ..cbData = data.length
        ..pbData = buffer;
      if (call(input, output) == 0) {
        throw StateError('DPAPI call failed');
      }
      final result = Uint8List.fromList(
        output.ref.pbData.asTypedList(output.ref.cbData),
      );
      _localFree(output.ref.pbData.cast());
      return result;
    } finally {
      calloc.free(buffer);
      calloc.free(input);
      calloc.free(output);
    }
  }
}

final class _DataBlob extends Struct {
  @Uint32()
  external int cbData;

  external Pointer<Uint8> pbData;
}

typedef _ProtectNative = Int32 Function(
  Pointer<_DataBlob> dataIn,
  Pointer<Utf16> description,
  Pointer<_DataBlob> entropy,
  Pointer<Void> reserved,
  Pointer<Void> prompt,
  Uint32 flags,
  Pointer<_DataBlob> dataOut,
);
typedef _ProtectDart = int Function(
  Pointer<_DataBlob> dataIn,
  Pointer<Utf16> description,
  Pointer<_DataBlob> entropy,
  Pointer<Void> reserved,
  Pointer<Void> prompt,
  int flags,
  Pointer<_DataBlob> dataOut,
);
typedef _UnprotectNative = Int32 Function(
  Pointer<_DataBlob> dataIn,
  Pointer<Pointer<Utf16>> description,
  Pointer<_DataBlob> entropy,
  Pointer<Void> reserved,
  Pointer<Void> prompt,
  Uint32 flags,
  Pointer<_DataBlob> dataOut,
);
typedef _UnprotectDart = int Function(
  Pointer<_DataBlob> dataIn,
  Pointer<Pointer<Utf16>> description,
  Pointer<_DataBlob> entropy,
  Pointer<Void> reserved,
  Pointer<Void> prompt,
  int flags,
  Pointer<_DataBlob> dataOut,
);
