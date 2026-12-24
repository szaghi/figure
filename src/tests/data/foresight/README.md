# foresight's gallery scripts: figure_test_foresight_corpus's suite

Thirteen scripts of foresight's cookbook gallery (szaghi/foresight `docs/examples/src`, at 4bfd588) and the data files
three of them read (`docs/examples/files`), copied so that the goldens do not move when foresight's gallery changes.
One script per family (szaghi/figure#17 1.4): dashes, fills, the key, TeX math, a map, images (a theme's palette
included), an RGB image, 3-D surfaces, a multiplot, a theme (vfd), polar, rotated labels.

`<script>.golden.png` is FIGURE's page of each script (headless, the CPU renderer), recorded by
`python3 scripts/foresight_corpus.py --record-goldens`, which never overwrites a golden.
