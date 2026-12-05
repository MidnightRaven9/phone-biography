# Phone Biography branding

The mark is a phone at night: an ivory handset outline, a brass crescent, a
single brass star, and two page lines. It uses the app's existing palette:

- story-card navy `#111527`
- brass `#E6B85C`
- ivory `#F3F1EA`
- page `#1B1B1D`
- card edge `#3A4058`

`icon.svg` is the legacy/fallback launcher icon. `mark.svg` is the adaptive-icon
foreground and `mark_monochrome.svg` is its Android themed-icon alpha mask.
`splash_icon.svg` is the navy medallion shown on the page colour during launch.

Android 12+ uses the system splash API (`values-v31` and `values-night-v31`);
Android 11 and older use the centred medallion layer-list in
`drawable/launch_background.xml`. Both land on the same page colour. The
medallion renders at 288dp (xxxhdpi) so the system splash has the size it
expects; the legacy layer-list scales it to 192dp.

Regenerate the Android PNGs after editing the SVGs:

```sh
assets/branding/render.sh
```

The script needs `rsvg-convert`. Android reads the rendered files from
`android/app/src/main/res`; the SVGs are source art and are not bundled into the
Flutter app.
