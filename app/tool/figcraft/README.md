# The app's screens in FigCraft

The owner redraws every screen (#831). These draw the screens as they are now, so
each session starts from exact copies, and read back what was changed.

The owner's files are in `~/Documents/BetterBudget screens`, outside the repository.
**Never write over one**: it may hold changes nobody has built yet.

## Draw a session's screens

Needs Python with `fonttools`, `pillow` and `numpy`, and `Onest-Variable.ttf` and
`Manrope-Variable.ttf` from `assets/fonts` installed on the Mac (FigCraft keeps no
fonts in a file).

1. Record. Every golden, and every `drawing(tester, 'name')` in a test, is kept as
   layers instead of compared. Run only the test files the session's screens are in.
   The computer's go with `FIGCRAFT_AS=mac`, or their menus, buttons and boxes come out
   taller than on the owner's Mac; the phone's go without it:

       FIGCRAFT_AS=mac FIGCRAFT_OUT=/some/folder flutter test test/drawings/scenes_test.dart test/ledger_screen_register_test.dart
       FIGCRAFT_OUT=/some/folder flutter test test/phone_screen_ledger_test.dart

   A few tests check something only a test's keyboard does and fail this way after their
   screen is recorded; what matters is that every screen's `.json` is new.

2. Build `plan.py`'s sessions, all or by name:

       python tool/figcraft/build.py /some/folder /another/folder "02 Ledger rows and entry"

3. Check each frame against the app's own picture, and look at the worst:

       python tool/figcraft/check.py /some/folder "/another/folder/02 Ledger rows and entry.figcraft"

   Below about 4% is letters: FigCraft draws every weight a little lighter than the
   app. A test's picture has black edges for shadows and boxes for emoji; the drawing
   has the real ones.

4. Keep a copy of the file as built, then give the owner theirs.

## Read back what the owner changed

    python tool/figcraft/changes.py BUILT.figcraft OWNERS.figcraft

A layer's name ends with where it comes from: the app's widget, and its key in
brackets. Comments left on the drawing are listed too.

## A new screen

Add `await drawing(tester, 'name');` where a test has it open (it does nothing in a
plain run), or a scene in `test/drawings/scenes_test.dart`; then name it in `plan.py`
and on #831. Only made-up ledgers, never anyone's real one.
