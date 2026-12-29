# Third-party assets

Assets in the app that UMEVA didn't make, with their licence. The in-app attribution is on You › About › Sources and methods › Licences (`VESS/Features/Profile/SourcesView.swift`). Keep the two in step.

## Country flags: flag-icons

| | |
|---|---|
| Source | https://github.com/lipis/flag-icons |
| Version | v7.10.0 (tag commit a5c42303493da4afb43613011795c7910e115e0e, released 2026-12-25) |
| Licence | MIT, Copyright (c) 2013 Panayiotis Lipiridis |
| Added | 2026-12-29 |
| Files | `flags/4x3/<code>.svg` as `VESS/Assets.xcassets/Flags/flag-<code>.imageset` (Preserve Vector Data, single scale). One change: the root `<svg>` gets `width="40" height="30"` (the viewBox and artwork are untouched), because without it the asset compiler rasterises each flag at 640×480 pt (1920×1440 px), about 12 MB in total |
| Used by | `VESSFlag`: You › Where you shop (country row and picker), product check's Better swaps header |

Only the codes `ShoppingLocation.countries()` can return are bundled: 257 flags, 1,950,405 bytes of SVG in the repo, about 744 KB in the compiled `Assets.car` before AC and TA were added (vector data plus a 120×90 px fallback each). AC and TA have no file of their own in flag-icons; they use its `flags/4x3/sh-ac.svg` and `sh-ta.svg` (Ascension and Tristan da Cunha, added 2026-12-29 from the same tag) as `flag-ac` and `flag-ta`. flag-icons has no flag for CQ, EA, EZ and QO; those show `VESSFlag`'s neutral placeholder. To update, download a new release into an empty folder (run nothing from it), copy the same `flags/4x3` files (and `sh-ac`, `sh-ta` as `flag-ac`, `flag-ta`), set the same root size and update this table.

Apart from that size, the SVGs are as published; the rounded 5:4 shape, the inner border and the top highlight are drawn in SwiftUI (`VESSFlag`).

### Licence text

```
The MIT License (MIT)

Copyright (c) 2013 Panayiotis Lipiridis

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies
of the Software, and to permit persons to whom the Software is furnished to do
so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
