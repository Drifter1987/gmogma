# Figma layers, pages and lock/hide — research notes

Sources (Figma's own help center):

- Layers panel, pages and the File tab: <https://help.figma.com/hc/en-us/articles/360039831974-Explore-the-navigation-bar-and-left-sidebar>
- Layer order / z-index and reordering: <https://help.figma.com/hc/en-us/articles/360039956914-Adjust-alignment-rotation-position-and-dimensions>
- Selecting layers, locked and hidden layers: <https://help.figma.com/hc/en-us/articles/360040449873-Select-layers-and-objects>

## What the documentation establishes

1. **The panel lists the current page only.** "The **Layers** panel in the left sidebar shows you every layer on the current page" — pages are separate canvases, and each page keeps its own layers.
2. **The list is front-to-back.** "The top layer is at the front and the bottom layer is at the back", and layer depth "corresponds to an object's `z-index`". Moving a row up brings the layer forward, down sends it back; release applies the new order.
3. **New layers go to the top.** "New layers are added to the top of the list, or to the top of the group, frame, or section it is contained within. Or, just above the layer you currently have selected."
4. **Children nest under their parent.** "Figma nests any child objects within their parent group or frame" — parents are frames/groups, children are the objects inside them, and the panel indents them (with expand/collapse arrows).
5. **Locked layers cannot be clicked on the canvas** ("you can't select it via the normal left-click selection process") but they *can* still be selected from a list of layers.
6. **Hidden layers cannot be selected at all** until visibility is turned back on ("If you hide a layer we won't show it in the Select layer menu").
7. Selection and layer identity are separate: every object on the canvas has exactly one row in the panel.

## How gmogma applies this

- A design file now holds **pages**, each with its own layer list; the panel's Pages section switches the active page, and the canvas, thumbnails and inspector all read the active page.
- `DesignFile.layers` stays **bottom-to-top** (draw order, last drawn on top), matching the renderer. The panel reverses it for display so the topmost layer is the first row, and a move in the panel is mapped back to draw order.
- Layer rows indent by **nesting**: a layer carries an optional `parentID`, and a shape drawn inside a frame becomes that frame's child. Child rows indent under their parent.
- **Lock** blocks canvas hit-testing, dragging and resizing, but the row stays selectable from the panel. **Hide** removes the layer from rendering and from hit-testing, and clears the selection if that layer was selected.
- Deleting a row deletes its children too, so no orphaned layers are left pointing at a missing parent.
- Old saved files (flat `layers`, no `pages`, no lock/hide flags) still decode: `DesignFile` and `DesignLayer` decode missing keys with sensible defaults and migrate a flat layer list into a single "Page 1".
