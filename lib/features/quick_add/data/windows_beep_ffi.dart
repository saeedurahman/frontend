import 'dart:ffi';

int Function(int)? _messageBeep;

/// Plays the Windows system sound via user32 `MessageBeep`.
void windowsMessageBeep({required bool success}) {
  _messageBeep ??= DynamicLibrary.open('user32.dll')
      .lookupFunction<Int32 Function(Uint32), int Function(int)>('MessageBeep');
  // MB_OK (0) is the soft "ding"; MB_ICONHAND (0x10) the error sound.
  _messageBeep!(success ? 0x00000000 : 0x00000010);
}
