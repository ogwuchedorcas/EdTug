import '../debug/emulator_setup.dart';

/// Where our own server lives (Vercel). If it moves, only this line changes.
const _liveServer = 'https://edtug-functions.vercel.app';

/// The full address of one of its doors, e.g. '/api/generate-quiz'.
Uri serverAddress(String path) => usingEmulators
    ? emulatorQuizServer.replace(path: path)
    : Uri.parse('$_liveServer$path');
