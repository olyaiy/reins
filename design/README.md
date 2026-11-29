# Design boards

Mock-ups for the Harness UI, made for the Claude Design canvas.

- `canvas/` holds the boards (`*.dc.html`) and the canvas index (`canvas.json`), as last published.
- `gen/` holds the Python scripts that write the boards. Each takes the output folder as its argument and reads provider logos from the folder named by `ICONS`:

  ```sh
  ICONS=/path/to/lobehub-icons/icons python3 gen/caps3.py canvas
  ```

  The logos come from `@lobehub/icons-static-svg` (MIT), downloaded separately.
- `render.swift` takes a PNG of a board without opening a window:

  ```sh
  swiftc -O render.swift -o render
  ./render "$PWD/canvas/Caps11Panel.dc.html" out.png 1440 900
  ```
