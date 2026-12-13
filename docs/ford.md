---
project: FIGURE
summary: Fortran Immediate-mode GUI for User interfaces, Rendering and Exploration
project_url: https://szaghi.github.io/figure
author: Stefano Zaghi
email: stefano.zaghi@cnr.it
src_dir: ../src
exclude_dir: ../src/tests
             ../src/examples
             ../src/third_party
output_dir: ./docs/ford
include: ../src/third_party/FUNDAL/src/lib
         ../src/lib
project_github: https://github.com/szaghi/figure
docmark: <
display: public
         private
proc_internals: true
coloured_edges: true
graph_maxdepth: 6
---

Fortran Immediate-mode GUI for User interfaces, Rendering and Exploration: Fortran bindings to Dear ImGui and ImPlot,
through the C APIs of cimgui and cimplot, on SDL3 and OpenGL 3, over a C ABI only.
