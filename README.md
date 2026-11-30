ControlStripView
===

Lays out one line of views, horizontally or vertically.

- When the views are shorter than the strip, they fill it: the gaps grow, the views grow, or the
  views stay together at the start or in the center.
- When they are longer, they keep their minimum size and spacing, and the strip scrolls.

Demo 
---

![alt tag](demo.gif)

Install
---

Install with swift package manager using this repo's URL

```
https://github.com/cemolcay/ControlStripView.git
```

Usage
---

An item is any `UIView`. It needs a size: constraints, an intrinsic size, or the frame that it has
when you add it.

``` swift
let strip = ControlStripView(axis: .horizontal, fill: .spacing, minimumSpacing: 18)
strip.setItems([oscillatorGroup, filterGroup, outputGroup])
```

`fill` decides what happens with the free length:

| Fill | When the items fit |
|---|---|
| `.none` | They are packed at the start |
| `.center` | They are one centered block |
| `.spacing` | The gaps grow |
| `.equalItems(minimum:maximum:)` | All items have the same length and grow, up to `maximum` |

When the items do not fit, each fill keeps `minimumSpacing` and scrolls.

`alignment` is the position on the cross axis: `.fill`, `.leading`, `.center` or `.trailing`. An item
can have its own: `strip.addItem(button, alignment: .center)`.

After an item changes its size or its `isHidden`, call:

``` swift
strip.setNeedsItemLayout()
```

Size
---

The strip has an intrinsic size on the cross axis (its largest item), so a horizontal strip needs no
height constraint. Strips can be items of a strip on the other axis:

``` swift
let screen = ControlStripView(axis: .vertical, fill: .center)
screen.setItems([controlStrip, stepStrip, faders])   // centered, or scrolls when the screen is short
```

Migrate from 1.x
---

- `ControlStripViewItem` is removed. Remove the conformance from your controls.
- `hugStripView` is `alignment: .fill` (the default). `centerInStripView` is `alignment: .center`.
  If both were false, use `.leading`.
- `spacing` is `minimumSpacing`.
- The strip measures an item from its constraints first, then from its frame.

Example
---

The repo includes an example usage of the view.

- The groups scroll in portrait, and spread in landscape.
- The column is centered, and scrolls when it does not fit.
