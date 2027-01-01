# Summit content packs

The Android UI never hard-codes lesson text. It loads a content pack with this layout:

```
content/
  catalog.json
  math/
    course.json
    lessons/
      01-place-value.json
      ...
```

A future subject such as reading uses the same shape:

```
content/
  catalog.json
  reading/
    course.json
    lessons/
      01-....json
```

## How the app finds content

1. If `files/content/catalog.json` exists on the device, that downloaded pack is used.
2. Otherwise the app reads the pack bundled in `assets/content`.

To ship a new pack from the cloud, download the same folder tree into the app's `files/content` directory and restart or refresh. The Kotlin screens stay the same.

## catalog.json

```json
{
  "schemaVersion": 1,
  "appName": "Summit",
  "defaultCourseId": "math",
  "courses": [
    {
      "id": "math",
      "title": "Math",
      "subtitle": "Middle-school math",
      "status": "available",
      "path": "math/course.json"
    }
  ]
}
```

`status` is `available` or `coming-soon`. Only available courses need a `path`.

## Lesson file

Each lesson JSON contains:

- `grades`: the grades the lesson is for, such as `[8]` or `[6, 7]`
- `theory`: definitions, properties, theorems, proofs, notes
- `examples`: worked steps and a final answer. Each lesson has at least 5 worked examples.
- `exercises`: four-choice practice questions with an explanation

`course.json` lesson entries also carry the same `grades` list so the Learn screens can show a chip without opening the lesson file.

Each exercise also has `grades`. A question can be for a later grade than the rest of its lesson, such as a Pythagorean item inside a triangles lesson.

### Exercise difficulty

Each math lesson has exactly 12 practice exercises: 4 `easy`, 4 `medium`, and 4 `hard`. Rank each item for a middle-school student:

- `easy`: recall a definition or fact, or do one familiar step
- `medium`: combine two steps, use a less obvious fact, or translate a short story
- `hard`: multi-step work, reverse a formula, or catch a common error

Within a lesson, list exercises in increasing difficulty: every `easy` item, then every `medium` item, then every `hard` item. Keep exercise `id` values stable when you reorder. Lesson practice shows all 12 questions in that order and labels each one Easy, Medium, or Hard. Mixed quiz and unit quiz sets each draw 12 questions: 4 easy, 4 medium, and 4 hard, then present easier ones first. Timed tests stay shuffled and still label each question.

Math is written as KaTeX: `$\\frac{3}{4}$` inline, `$$...$$` for display.

### Optional figures

Any theory block, worked example, or exercise may include an optional `figure` object. The UI draws it with `LessonFigure` below the text.

`figure.type` values:

| type | Use |
|------|-----|
| `coordinate` | Coordinate plane (default if omitted): axes, grid, lines, points, rise/run, vertical guides |
| `number-line` | Inequalities and integers: requires `numberLine` |
| `bar` | Category bar graph: `bars` with gaps |
| `histogram` | Grouped numerical data: same `bars`, bars touch |
| `line-graph` | Change over time: `series` of `{x, y, label?}` |
| `circle` | Circle graph: `slices` with `label` and `value` (relative sizes) |
| `scatter` | Scatter plot: `series`, optional `fitLine` |
| `geometry` | Plane and solid drawings: `shapes` list (see below) |

Common fields on `figure`:

- `caption` — short text under the graph
- `xMin`, `xMax`, `yMin`, `yMax` — coordinate/scatter bounds
- `points` — `{x, y, label?, color?}` where `color` is `navy`, `teal`, `coral`, `good`, or `muted`
- `lines` — `{m, b}` for $y = mx + b$, or `{x}` for a vertical line; optional `label`, `color`
- `segments` — line segments `{x1, y1, x2, y2, dashed?, color?}`
- `riseRun` — `{x1, y1, x2, y2}` draws dashed rise and run for slope
- `verticalGuides` — list of $x$-values (e.g. vertical line test)
- `numberLine` — `{min, max, marks?, rays?}`; `rays` use `{from, direction: "left"|"right", open}`
- `bars` — `{label, value}`
- `series` — `{x, y, label?}` for line graphs and scatter plots
- `slices` — `{label, value, color?}` for circle graphs
- `fitLine` — `{m, b, color?}` on scatter plots
- `shapes` — geometry drawings when `type` is `geometry`

### Geometry figures

A `geometry` figure is a list of `shapes`. Coordinates use math axes: $x$ increases right and $y$ increases up. The renderer fits the drawing to the card. Canvas labels must be plain text such as `A`, `90°`, or `5 cm`. Do not put `$...$` in shape labels. Captions still go through math rendering, so a caption may use `$90^\\circ$`.

Each shape has a `kind`:

| kind | Use |
|------|-----|
| `point` | `x`, `y`, optional `label` |
| `segment` | endpoints `x1,y1` to `x2,y2`; optional `label`, `ticks`, `dashed`, `color` |
| `ray` | endpoint `x1,y1` through `x2,y2`; optional `label` |
| `line` | two points on the line; drawn with arrows; optional `label` |
| `angle` | vertex `x,y` and ray points `(x1,y1)`, `(x2,y2)`; optional `measure`, `rightAngle`, `label` |
| `polygon` | `vertices` as `{x, y, label?}`; optional `sideLabels`, `fill`, `color` |
| `circle` | center `x,y` and `radius`; optional `showRadius`, `showDiameter`, `showCenter`, `label` |
| `sector` | circle plus `startDeg` and `sweepDeg`; optional fill and `measure` |
| `arc` | same angles as a sector, without filling the slice |
| `label` | free text at `x,y` |
| `parallel-transversal` | two parallel lines cut by a transversal; optional numbered angles, `given`, `givenIndex` |
| `crossing-lines` | two crossing lines with numbered vertical angles |
| `right-triangle` | legs `width` and `height`; optional side labels |
| `pythagorean-square` | four right triangles in a square of side $a+b$ |
| `rectangular-prism` | `width`, `height`, `depth`; optional labels |
| `cylinder` | `radius` and `height` |
| `cone` | `radius` and `height`; optional slant |
| `pyramid` | square base `width` and `height` |
| `sphere` | `radius` |

`color` is `navy`, `teal`, `coral`, `good`, or `muted`. `ticks` draws that many hatch marks on a segment so equal sides can be marked. For `parallel-transversal`, `givenIndex` is the angle number 1–8 and `given` is the plain-text measure shown there.

The Gradle task `copyContentPacks` copies this `content/` folder into the app assets at build time.
