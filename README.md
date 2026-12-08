# Prismatic

Liquid Glass theme tweak for YouTube Music (iOS).

- iOS 26+: real `UIGlassEffect`. Older iOS: system material blur.
- Floating glass tab bar and mini player
- Rainbow "prism edge" hairline with slow shimmer
- Settings: **3-finger long press** anywhere in the app

## Build

**On GitHub (no Mac needed):** push this folder to a repo, open the Actions tab,
run "Build Prismatic", download the `Prismatic-dylib` artifact.

**On a Mac:** install [Theos](https://theos.dev/docs/installation), then run `make`.
The dylib lands in `.theos/obj/Prismatic.dylib`.

## Inject

Inject `Prismatic.dylib` into a decrypted YouTube Music IPA (decrypted from your
own device) using Feather, Sideloadly, Azule or Cyan. Enable the option to inject
CydiaSubstrate/Substitute (the hooks need it), then sideload with your own cert.

## IMPORTANT: fix the class names first

`PrismaticTargets.h` contains guessed class names. They may not match your
YouTube Music version. To find the real ones:

1. Install the IPA and open it.
2. 3-finger long press, then **Copy view hierarchy**.
3. Paste the dump somewhere, find the tab bar and mini player containers, and
   put their class names in `PrismaticTargets.h`.

## Known limits

- Glass only looks like glass when there is content behind it. YouTube Music's
  tab bar sits below the content, so expect a dark tinted capsule there until
  the layout is changed to extend content underneath.
- Insets and radii are in `Tweak.x` (`PRInsets`, `PRRadius`). Tune them.
- Not yet themed: player controls, album-art tinting, cards.
