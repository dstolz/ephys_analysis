"""Write the button and section icons of the analysis app, the dataset browser and the pipeline app's tabs as SVG files.

    python tools/makeButtonIcons.py

Each icon below is drawn once, on a 24 x 24 grid in the toolbar icons' style
(analysis/icons/toolbar: 2 px round strokes, shown at 16 px). It is written
twice:

    analysis/icons/buttons/<name>.svg        dark strokes, a blue / red accent,
                                             for the light buttons and the
                                             section headers
    analysis/icons/buttons/light/<name>.svg  all white, for the colored buttons
                                             (primary, confirm, danger) and the
                                             dark supersection headers

The apps read them with buttonIcon(<name>) (analysis/buttonIcon.m); styleButton swaps a button's icon to its light/ twin when the button is colored
and back when it is not. Edit an icon here, never the SVG files, and run this
again. Files of names no longer listed are removed.
"""
import os

STROKE = "#2e3a46"   # the toolbar icons' ink
ACCENT = "#2673cc"   # the toolbar icons' blue
DANGER = "#cc4033"   # the toolbar Cancel's red
FACE = "#e3ebf5"     # a light button's face (styleButton "secondary"), to hide what is behind a shape

# name -> SVG elements. {s} the ink, {a} the accent, {r} the red accent, {f} the button face ("none" when light).
ICONS = {
    # --- lists of things: add, remove, copy, move ---
    "add": '<path d="M12 5v14M5 12h14"/>',
    "remove": '<path d="M4 7h16"/><path d="M9.5 7V4h5v3"/><path d="M6 7l1 13h10l1-13"/>'
              '<path d="M10 11v5.5M14 11v5.5" stroke="{r}"/>',
    "duplicate": '<rect x="8" y="8" width="13" height="13" rx="2"/>'
                 '<path d="M16 8V5a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v9a2 2 0 0 0 2 2h3"/>',
    "up": '<path d="M12 20V4M5 11l7-7 7 7"/>',
    "down": '<path d="M12 4v16M5 13l7 7 7-7"/>',
    "edit": '<path d="M4 20h4L19 9l-4-4L4 16z"/><path d="M13 7l4 4"/>',
    "checkAll": '<rect x="3" y="3" width="18" height="18" rx="3"/><path d="M7.5 12.5l3 3 6-7" stroke="{a}"/>',
    "checkNone": '<rect x="3" y="3" width="18" height="18" rx="3"/>',
    "checkInvert": '<rect x="3" y="3" width="18" height="18" rx="3"/>'
                   '<path d="M7 18h9a2 2 0 0 0 2-2V7z" fill="{a}" stroke="none"/>',
    # table rows ticked: every row, the selected (shaded) row only, none (red x)
    "tickVisible": '<path d="M11 6h10M11 12h10M11 18h10"/>'
                   '<path d="M3 6l2 2 3.5-3.5M3 12l2 2 3.5-3.5M3 18l2 2 3.5-3.5" stroke="{a}"/>',
    "tickSelected": '<rect x="1" y="8" width="22" height="8" rx="2" fill="{a}" stroke="none" opacity="0.3"/>'
                    '<path d="M11 6h10M11 12h10M11 18h10"/><path d="M3 12l2 2 3.5-3.5" stroke="{a}"/>',
    "tickClear": '<path d="M11 6h10M11 12h10M11 18h10"/><path d="M3 9.5l5 5M8 9.5l-5 5" stroke="{r}"/>',
    "checklist": '<path d="M11 6h10M11 12h10M11 18h10"/><path d="M3 6l2 2 3.5-3.5M3 12l2 2 3.5-3.5" stroke="{a}"/>'
                 '<path d="M4 18h3"/>',
    "copySettings": '<path d="M9 5H7a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h4"/><path d="M15 5h2a2 2 0 0 1 2 2v3"/>'
                    '<rect x="9" y="3" width="6" height="4" rx="1"/><path d="M8.5 11h5M8.5 15h2"/>'
                    '<path d="M14 17h7M18 14l3 3-3 3" stroke="{a}"/>',
    "applyLast": '<path d="M4 20L14 10"/><path d="M14 10l2.5-2.5 2 2L16 12z"/>'
                 '<path d="M18 2.5v3M16.5 4h3M20.5 12v2.5M19.25 13.25h2.5M9.5 3.5v2.5M8.25 4.75h2.5" stroke="{a}"/>',
    "applyAll": '<rect x="2" y="9" width="6" height="6" rx="1" fill="{a}" stroke="{a}"/>'
                '<path d="M8 12h3M11 5v14M11 5h3M11 12h3M11 19h3"/>'
                '<rect x="15" y="3" width="6" height="4" rx="1"/><rect x="15" y="10" width="6" height="4" rx="1"/>'
                '<rect x="15" y="17" width="6" height="4" rx="1"/>',
    "link": '<path d="M10 13.5a4.5 4.5 0 0 0 6.4.4l3-3a4.5 4.5 0 0 0-6.4-6.4l-1.6 1.6"/>'
            '<path d="M14 10.5a4.5 4.5 0 0 0-6.4-.4l-3 3a4.5 4.5 0 0 0 6.4 6.4l1.6-1.6"/>',
    "listAdd": '<path d="M3 6h14M3 11h10M3 16h7"/><path d="M18 13v8M14 17h8" stroke="{a}"/>',
    "listRemove": '<path d="M3 6h14M3 11h10M3 16h7"/><path d="M14 17h8" stroke="{r}"/>',
    "apply": '<path d="M4.5 12.5l5 5L20 7" stroke="{a}"/>',
    "close": '<path d="M6 6l12 12M18 6L6 18"/>',
    # --- files and folders ---
    "browse": '<path d="M3 19V6a2 2 0 0 1 2-2h4l2 2h6a2 2 0 0 1 2 2v2"/><path d="M3 19l3-8h15l-3 8z"/>',
    "folderAdd": '<path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>'
                 '<path d="M12 10.5v6M9 13.5h6" stroke="{a}"/>',
    "figureFolder": '<path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>'
                    '<path d="M8 16.5v-3M12 16.5v-5M16 16.5v-2" stroke="{a}"/>',
    "openFile": '<path d="M14 3H6a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V9z"/><path d="M14 3v6h6"/>'
                '<path d="M8.5 17.5l5-5M10 12.5h3.5V16" stroke="{a}"/>',
    "save": '<path d="M5 3h11l5 5v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z"/><path d="M7 3v5h8V3"/>'
            '<path d="M7 21v-7h10v7"/>',
    "update": '<path d="M4 9V5a2 2 0 0 1 2-2h8l6 6v10a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2v-2"/><path d="M14 3v6h6"/>'
              '<path d="M2 13h9M8 10l3 3-3 3" stroke="{a}"/>',
    "import": '<path d="M12 3v11M7.5 9.5L12 14l4.5-4.5" stroke="{a}"/>'
              '<path d="M4 14v5a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-5"/>',
    "export": '<path d="M12 14V3M7.5 7.5L12 3l4.5 4.5" stroke="{a}"/>'
              '<path d="M4 14v5a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-5"/>',
    "report": '<path d="M14 3H6a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V9z"/><path d="M14 3v6h6"/>'
              '<path d="M7.5 17.5l3-3.5 2.5 2 3.5-4" stroke="{a}"/>',
    # --- data, scanning and signals ---
    "scan": '<path d="M3 5h12M3 10h7M3 15h5"/><circle cx="15.5" cy="14.5" r="4.5"/><path d="M18.8 17.8L21.5 20.5"/>',
    "filter": '<path d="M3 4h18l-7 8.5V19l-4 2v-8.5z"/>',
    "downsample": '<path d="M2 12c1.5-5 3.5-5 5 0s3.5 5 5 0"/>'
                  '<circle cx="2.8" cy="10" r="1.3" fill="{a}" stroke="{a}" stroke-width="1"/>'
                  '<circle cx="7" cy="12" r="1.3" fill="{a}" stroke="{a}" stroke-width="1"/>'
                  '<circle cx="11.2" cy="14" r="1.3" fill="{a}" stroke="{a}" stroke-width="1"/>'
                  '<path d="M18.5 4v14M15.5 15l3 3 3-3"/>',
    "probe": '<path d="M9 2h6v13l-3 7-3-7z"/>'
             '<circle cx="12" cy="6" r="1" fill="{a}" stroke="{a}"/><circle cx="12" cy="9.5" r="1" fill="{a}" stroke="{a}"/>'
             '<circle cx="12" cy="13" r="1" fill="{a}" stroke="{a}"/>',
    "rawTrace": '<path d="M2 12h2.5l1.5-5 2 10 2-8 1.5 5 1.5-3h1.5l1.5-6 2 11 1.5-6.5 1 2.5H22"/>',
    "trialTable": '<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M3 9.5h18M3 15h18"/>'
                  '<path d="M9 4v16" stroke="{a}"/>',
    "barCounts": '<path d="M2 21h20"/>'
                 '<rect x="4.5" y="12" width="4" height="9" rx="0.5" fill="{a}" stroke="{a}" stroke-width="1"/>'
                 '<rect x="10" y="5" width="4" height="16" rx="0.5" fill="{a}" stroke="{a}" stroke-width="1"/>'
                 '<rect x="15.5" y="9" width="4" height="12" rx="0.5" fill="{a}" stroke="{a}" stroke-width="1"/>',
    "epochDiagram": '<rect x="5" y="5" width="14" height="12" fill="{a}" stroke="none" opacity="0.35"/>'
                    '<path d="M5 5v12M19 5v12" stroke="{a}"/><path d="M2 17h20"/><path d="M10 3v17"/>',
    # --- checking and running ---
    "validate": '<circle cx="12" cy="12" r="9"/><path d="M8 12.5l2.5 2.5 5.5-6" stroke="{a}"/>',
    "info": '<circle cx="12" cy="12" r="9"/><path d="M12 11v5.5" stroke="{a}"/>'
            '<circle cx="12" cy="7.5" r="0.6" fill="{a}" stroke="{a}" stroke-width="1.6"/>',
    "help": '<circle cx="12" cy="12" r="9"/><path d="M9.3 9.3a2.8 2.8 0 0 1 5.4 1c0 1.9-2.7 2.3-2.7 4.2" stroke="{a}"/>'
            '<circle cx="12" cy="17.4" r="0.6" fill="{a}" stroke="{a}" stroke-width="1.6"/>',
    "plan": '<rect x="5" y="4" width="14" height="18" rx="2"/><rect x="9" y="2" width="6" height="4" rx="1"/>'
            '<path d="M9 11h6M9 15h6M9 19h4"/>',
    "test": '<path d="M9 3h6M10 3v6l-5.4 9.5A1.7 1.7 0 0 0 6 21h12a1.7 1.7 0 0 0 1.4-2.5L14 9V3"/>'
            '<path d="M7.2 15h9.6" stroke="{a}"/>',
    "run": '<path d="M7 4l13 8-13 8z" fill="{a}" stroke="{a}"/>',
    "stop": '<rect x="5" y="5" width="14" height="14" rx="2" fill="{r}" stroke="{r}"/>',
    # --- the preview ---
    "preview": '<path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3" fill="{a}" stroke="{a}"/>',
    "redraw": '<path d="M20 11a8 8 0 0 0-14.3-4.9L4 8"/><path d="M4 3v5h5"/>'
              '<path d="M4 13a8 8 0 0 0 14.3 4.9L20 16"/><path d="M20 21v-5h-5"/>',
    "exportPreview": '<rect x="3" y="7" width="13" height="13" rx="2"/><path d="M5.5 17l3-3.5 2.5 2 2.5-2.5"/>'
                     '<path d="M14 3h7v7M21 3l-8 8" stroke="{a}"/>',
    "code": '<path d="M8 7l-5 5 5 5M16 7l5 5-5 5"/><path d="M14 4l-4 16" stroke="{a}"/>',
    "openWindow": '<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M3 8h18"/>'
                  '<path d="M9.5 16.5l5-5M11 11.5h3.5V15" stroke="{a}"/>',
    "arrange": '<path d="M12 3v18M3 12h18"/><path d="M9 6l3-3 3 3M9 18l3 3 3-3M6 9l-3 3 3 3M18 9l3 3-3 3"/>',
    "templateApply": '<path d="M10 3h4v5l-1 2h5a2 2 0 0 1 2 2v3H4v-3a2 2 0 0 1 2-2h5l-1-2z"/>'
                     '<path d="M4 20h16" stroke="{a}"/>',
    # --- panels on the page ---
    "newPanel": '<rect x="3" y="3" width="18" height="18" rx="2"/><path d="M10 3v18"/>'
                '<path d="M15.5 9v6M12.5 12h6" stroke="{a}"/>',
    "panelType": '<rect x="3" y="3" width="18" height="18" rx="2"/><path d="M11 3v18M3 12h8"/>'
                 '<path d="M16 7.6l1.3 2.6 2.7.4-2 1.9.5 2.8-2.5-1.3-2.5 1.3.5-2.8-2-1.9 2.7-.4z" '
                 'fill="{a}" stroke="{a}" stroke-width="1"/>',
    "corners": '<path d="M3 9V3h6M21 15v6h-6"/><path d="M8 8l8 8" stroke="{a}" stroke-dasharray="2 3"/>',
    "bringForward": '<rect x="3" y="9" width="12" height="12" rx="2"/>'
                    '<rect x="9" y="3" width="12" height="12" rx="2" fill="{a}" stroke="{a}"/>',
    "sendBack": '<rect x="9" y="3" width="12" height="12" rx="2" fill="{a}" stroke="{a}"/>'
                '<rect x="3" y="9" width="12" height="12" rx="2" fill="{f}"/>',
    "addLine": '<path d="M3 3v18h18"/><path d="M10 5v12" stroke="{a}"/><path d="M17 3.5v6M14 6.5h6"/>',
    "addPatch": '<path d="M3 3v18h18"/><rect x="8" y="5" width="5" height="12" fill="{a}" stroke="none" opacity="0.5"/>'
                '<path d="M8 5v12M13 5v12" stroke="{a}"/><path d="M18 3.5v6M15 6.5h6"/>',
    "firstSpike": '<path d="M4 3v18" stroke-dasharray="2 2.5"/><path d="M15 4v4M19 4v4M14 10v4M19.5 10v4M16.5 16v4M20.5 16v4"/>'
                  '<circle cx="9" cy="6" r="1.8" fill="{a}" stroke="{a}"/><circle cx="8" cy="12" r="1.8" fill="{a}" stroke="{a}"/>'
                  '<circle cx="11" cy="18" r="1.8" fill="{a}" stroke="{a}"/>',
    "boxPlot": '<path d="M3 12h4M17 12h4M3 9v6M21 9v6"/><rect x="7" y="7" width="10" height="10" rx="1"/>'
               '<path d="M12 7v10" stroke="{a}"/>',
    # --- looks ---
    "palette": '<path d="M12 3a9 9 0 1 0 0 18c1.1 0 1.8-.8 1.8-1.8 0-.5-.2-.9-.5-1.2-.3-.3-.5-.8-.5-1.2 '
               '0-1 .8-1.8 1.8-1.8h1.9a4.5 4.5 0 0 0 4.5-4.5C21 6.5 17 3 12 3z"/>'
               '<circle cx="7.5" cy="11" r="1.4" fill="{a}" stroke="none"/><circle cx="10" cy="7" r="1.4" fill="{a}" stroke="none"/>'
               '<circle cx="15" cy="7.5" r="1.4" fill="{a}" stroke="none"/>',
    "designSave": '<g transform="translate(-1 -1) scale(0.85)"><path d="M12 3a9 9 0 1 0 0 18c1.1 0 1.8-.8 1.8-1.8 '
                  '0-.5-.2-.9-.5-1.2-.3-.3-.5-.8-.5-1.2 0-1 .8-1.8 1.8-1.8h1.9a4.5 4.5 0 0 0 4.5-4.5C21 6.5 17 3 12 3z"/>'
                  '<circle cx="7.5" cy="11" r="1.4" fill="{s}" stroke="none"/><circle cx="10" cy="7" r="1.4" fill="{s}" stroke="none"/>'
                  '<circle cx="15" cy="7.5" r="1.4" fill="{s}" stroke="none"/></g>'
                  '<path d="M19 15v7M15.5 18.5h7" stroke="{a}"/>',
    "brush": '<path d="M18.5 3l2.5 2.5-9.5 9.5L9 12.5z"/>'
             '<path d="M9 12.5c-2.5 0-4 1.6-4 4 0 1.5-1 2.5-2 3 3.6.6 8.3-1 8.5-5" fill="{a}" stroke="{a}"/>',
    "forget": '<path d="M9 20h11"/><path d="M4.6 15.4l9-9a2 2 0 0 1 2.8 0l3.2 3.2a2 2 0 0 1 0 2.8L13 19H8.2z"/>'
              '<path d="M9.5 10.5l6 6" stroke="{a}"/>',
    # --- the figure editor's section headers (formSection Icon=) ---
    "panel": '<rect x="3" y="3" width="18" height="18" rx="2"/><path d="M7 16l3-4 3 2 4-6" stroke="{a}"/>',
    "observations": '<circle cx="12" cy="12" r="7.5"/><circle cx="12" cy="12" r="2.5" fill="{a}" stroke="{a}"/>'
                    '<path d="M12 2v3M12 19v3M2 12h3M19 12h3"/>',
    "align": '<path d="M2 8h7l2-3 2 6 2-3h7M2 17h7l2-3 2 6 2-3h7"/><path d="M12 2v20" stroke="{a}" stroke-dasharray="2 2"/>',
    "layout": '<rect x="3" y="3" width="18" height="18" rx="2"/><path d="M3 10h18M10 10v11"/>',
    "latency": '<circle cx="12" cy="13.5" r="7.5"/><path d="M12 13.5V9.5" stroke="{a}"/><path d="M9.5 2.5h5M12 2.5v3.5"/>'
               '<path d="M18.5 6.5l1.5-1.5"/>',
    "sessions": '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>'
                '<path d="M7 14h2M11 14h2M15 14h2M7 17.5h2M11 17.5h2" stroke="{a}"/>',
    "panelAlign": '<rect x="3" y="3" width="18" height="18" rx="2"/><path d="M6 15l3-3 3 3 3-6 3 3"/>'
                  '<path d="M12 5.5v13" stroke="{a}" stroke-dasharray="2 2"/>',
    "layers": '<path d="M12 3l9 5-9 5-9-5z" fill="{f}"/><path d="M3 12.5l9 5 9-5" /><path d="M3 16.5l9 5 9-5" stroke="{a}"/>',
    "analysis": '<path d="M18 6.5V4H6l6.5 8L6 20h12v-2.5"/>',
    "display": '<path d="M3 3v18h18"/><path d="M6 16c3-1 4-8 7-8s3.5 5 7 4" stroke="{a}"/>',
    "axes": '<path d="M6 3v15h15"/><path d="M3 6h3M3 10h3M3 14h3M10 18v3M14 18v3M18 18v3"/>',
    "waveform": '<path d="M2 10h5c1 0 1.5 9.5 3 9.5s2.2-14 4-14S15.5 10 22 10" stroke="{a}"/>',
    "annotations": '<path d="M4 5h16v11H9.5L4 20z"/><path d="M8 9h8M8 12.5h5" stroke="{a}"/>',
    # --- the pipeline app's tabs (EphysPipelineApp build*Tab) ---
    # stepping, resetting, clearing
    "prev": '<path d="M15 5l-7 7 7 7"/>',
    "next": '<path d="M9 5l7 7-7 7"/>',
    "nextTodo": '<path d="M4 5l7 7-7 7"/><circle cx="18" cy="12" r="3.5" stroke="{a}"/>',
    "reset": '<path d="M2 4v6h6"/><path d="M4.5 15a8.5 8.5 0 1 0 2-8.9L2 10"/>',
    "clear": '<circle cx="12" cy="12" r="9"/><path d="M9 9l6 6M15 9l-6 6" stroke="{r}"/>',
    "fitView": '<path d="M3 9V3h6M21 9V3h-6M3 15v6h6M21 15v6h-6"/><rect x="9" y="9" width="6" height="6" rx="1" stroke="{a}"/>',
    "zoomIn": '<circle cx="10.5" cy="10.5" r="7"/><path d="M15.6 15.6L21 21"/><path d="M10.5 7.5v6M7.5 10.5h6" stroke="{a}"/>',
    "zoomOut": '<circle cx="10.5" cy="10.5" r="7"/><path d="M15.6 15.6L21 21"/><path d="M7.5 10.5h6" stroke="{a}"/>',
    "pagePrev": '<path d="M11 5l-7 7 7 7M19 5l-7 7 7 7"/>',
    "pageNext": '<path d="M5 5l7 7-7 7M13 5l7 7-7 7"/>',
    "taller": '<path d="M12 21V3M7.5 7.5L12 3l4.5 4.5M7.5 16.5L12 21l4.5-4.5"/><path d="M3 12h4M17 12h4" stroke="{a}"/>',
    "shorter": '<path d="M12 3v6M8.5 5.5L12 9l3.5-3.5M12 21v-6M8.5 18.5L12 15l3.5 3.5"/><path d="M3 12h18" stroke="{a}"/>',
    "autoScale": '<path d="M3 3v18h18"/><path d="M6 13h2.5l1.5-6 2.5 10 2-7 1.5 3H20" stroke="{a}"/>',
    # the controls above a plot folded away (a chevron up to their edge) and back (down from it)
    "hideControls": '<path d="M3 4h18"/><path d="M6 17l6-6 6 6" stroke="{a}"/>',
    "showControls": '<path d="M3 4h18"/><path d="M6 11l6 6 6-6" stroke="{a}"/>',
    # folders, files and other windows
    "openFolder": '<path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>'
                  '<path d="M9.5 16.5l5-5M11 11.5h3.5V15" stroke="{a}"/>',
    "log": '<path d="M14 3H6a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V9z"/><path d="M14 3v6h6"/>'
           '<path d="M8 13h8M8 17h5" stroke="{a}"/>',
    "clipboard": '<rect x="5" y="4" width="14" height="18" rx="2"/><rect x="9" y="2" width="6" height="4" rx="1" fill="{f}"/>'
                 '<path d="M12 10v7M9 14l3 3 3-3" stroke="{a}"/>',
    "copyFiles": '<rect x="2" y="3" width="9" height="9" rx="1.5"/><rect x="13" y="12" width="9" height="9" rx="1.5"/>'
                 '<path d="M14.5 5h1.5a2 2 0 0 1 2 2v2.5M15.5 7.5L18 10l2.5-2.5" stroke="{a}"/>',
    "copyAnalysis": '<path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>'
                    '<path d="M8 13h8M13 10l3 3-3 3" stroke="{a}"/>',
    "manifest": '<path d="M14 3H6a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V9z"/><path d="M14 3v6h6"/>'
                '<path d="M8 13h8M8 17h6"/>',
    "analysisApp": '<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M3 8h18"/>'
                   '<path d="M6.5 17l3.5-4 3 2.5 4.5-5" stroke="{a}"/>',
    "phy": '<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M6 13h3.5l1.5 4 2.5-10 1.5 6H18" stroke="{a}"/>',
    "browser": '<circle cx="12" cy="12" r="9"/><path d="M3 12h18"/>'
               '<path d="M12 3c-3.5 3-3.5 15 0 18M12 3c3.5 3 3.5 15 0 18" stroke="{a}"/>',
    "toWorkspace": '<rect x="3" y="11" width="18" height="10" rx="2"/><path d="M3 16h18M9 11v10M15 11v10"/>'
                   '<path d="M12 2v6M9.5 5.5L12 8l2.5-2.5" stroke="{a}"/>',
    # datasets, tags and schedules
    "tag": '<path d="M3 4.5v7.2a2 2 0 0 0 .6 1.4l8 8a2 2 0 0 0 2.8 0l6.5-6.5a2 2 0 0 0 0-2.8l-8-8A2 2 0 0 0 11.5 3h-7'
           'A1.5 1.5 0 0 0 3 4.5z"/><circle cx="7.5" cy="7.5" r="1.2" fill="{a}" stroke="{a}"/>',
    "variables": '<path d="M8 3H7a2 2 0 0 0-2 2v4.5A2.5 2.5 0 0 1 3 12a2.5 2.5 0 0 1 2 2.5V19a2 2 0 0 0 2 2h1"/>'
                 '<path d="M16 3h1a2 2 0 0 1 2 2v4.5a2.5 2.5 0 0 0 2 2.5 2.5 2.5 0 0 0-2 2.5V19a2 2 0 0 1-2 2h-1"/>'
                 '<path d="M9.5 9.5l5 5M14.5 9.5l-5 5" stroke="{a}"/>',
    "applyTicked": '<path d="M3 5l2 2 3.5-3.5M3 11l2 2 3.5-3.5" stroke="{a}"/><path d="M12 5h9M12 11h9"/>'
                   '<path d="M4 18h15M15.5 14.5L19 18l-3.5 3.5"/>',
    "assign": '<path d="M3 12h9M8.5 8l4 4-4 4" stroke="{a}"/><path d="M16 6h5M16 12h5M16 18h5"/>',
    "unlink": '<path d="M10 13.5a4.5 4.5 0 0 0 6.4.4l3-3a4.5 4.5 0 0 0-6.4-6.4l-1.6 1.6"/>'
              '<path d="M14 10.5a4.5 4.5 0 0 0-6.4-.4l-3 3a4.5 4.5 0 0 0 6.4 6.4l1.6-1.6"/><path d="M4 4l16 16" stroke="{r}"/>',
    "schedule": '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3.5 2" stroke="{a}"/>',
    "prefetch": '<path d="M12 3v9M8 8.5l4 4 4-4" stroke="{a}"/><path d="M4 13v3a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-3"/>'
                '<path d="M8 22h8"/>',
    "approveNext": '<path d="M2.5 12.5l4 4L14 8" stroke="{a}"/><path d="M16.5 7l5 5-5 5"/>',
    "unreviewed": '<circle cx="12" cy="12" r="9" stroke-dasharray="3 3.3"/><path d="M8 12.5l2.5 2.5 5.5-6"/>',
    "derived": '<circle cx="5" cy="12" r="2"/><path d="M7 12h3c4 0 3-6 7-6M10 12c4 0 3 6 7 6"/>'
               '<circle cx="19" cy="6" r="2" stroke="{a}"/><circle cx="19" cy="18" r="2" stroke="{a}"/>',
    "events": '<path d="M2 17h4V7h5v10h4V7h5v10h2" stroke="{a}"/>',
    # probes, artifacts and sorting
    "probeDesign": '<path d="M6 2h6v13l-3 7-3-7z"/><circle cx="9" cy="6" r="1" fill="{a}" stroke="{a}"/>'
                   '<circle cx="9" cy="10" r="1" fill="{a}" stroke="{a}"/><path d="M18.5 4v7M15 7.5h7" stroke="{a}"/>',
    "channelMap": '<circle cx="4" cy="5" r="1.6" fill="{s}"/><circle cx="4" cy="12" r="1.6" fill="{s}"/>'
                  '<circle cx="4" cy="19" r="1.6" fill="{s}"/><circle cx="20" cy="5" r="1.6" fill="{s}"/>'
                  '<circle cx="20" cy="12" r="1.6" fill="{s}"/><circle cx="20" cy="19" r="1.6" fill="{s}"/>'
                  '<path d="M7.5 5l9 7M7.5 12l9 7M7.5 19l9-14" stroke="{a}"/>',
    "detect": '<path d="M2 14h4.5L8 12l1.5 2H12l2-10 2 10h6"/><path d="M10.5 19.5h7" stroke="{r}"/>',
    "manualPeriods": '<rect x="4" y="9" width="8" height="10" fill="{a}" stroke="none" opacity="0.35"/>'
                     '<path d="M4 9v10M12 9v10" stroke="{a}"/><path d="M2 19h20"/><path d="M15 10l5-5 2 2-5 5h-2z"/>',
    "shade": '<rect x="8" y="3" width="8" height="18" fill="{a}" stroke="none" opacity="0.35"/>'
             '<path d="M2 12h4l2-5 3 10 2.5-8 1.5 3H22"/>',
    "eventLines": '<path d="M2 15h4l1.5-3 2 6 2-4.5 1.5 1.5H22"/><path d="M7 3v18M16 3v18" stroke="{a}"/>',
    "measure": '<path d="M3 16L16 3l5 5L8 21z"/><path d="M7.5 11.5l2 2M10.5 8.5l2 2M13.5 5.5l2 2" stroke="{a}"/>',
    "suggest": '<path d="M9.5 19h5M10.5 22h3"/><path d="M12 2a6.5 6.5 0 0 0-3.9 11.7c.7.5 1.1 1.3 1.2 2.3h5.4'
               'c.1-1 .5-1.8 1.2-2.3A6.5 6.5 0 0 0 12 2z" stroke="{a}"/>',
    "components": '<path d="M2 6c2-3.5 4-3.5 6 0s4 3.5 6 0 4-3.5 6 0"/>'
                  '<path d="M2 12c2-3.5 4-3.5 6 0s4 3.5 6 0 4-3.5 6 0" stroke="{a}"/>'
                  '<path d="M2 18c2-3.5 4-3.5 6 0s4 3.5 6 0 4-3.5 6 0"/>',
    "neighbors": '<circle cx="12" cy="12" r="9" stroke-dasharray="2 3.65"/>'
                 '<circle cx="12" cy="12" r="2.5" fill="{a}" stroke="{a}"/>',
    "allUnits": '<path d="M2 8h4l1.5 3 2.5-7 2 4H22"/><path d="M2 17h7l1.5 3 2.5-7 2 4H22" stroke="{a}"/>',
    "tune": '<path d="M4 6h9M19 6h1M4 12h2M12 12h8M4 18h8M18 18h2"/><circle cx="16" cy="6" r="2.2" stroke="{a}"/>'
            '<circle cx="9" cy="12" r="2.2" stroke="{a}"/><circle cx="15" cy="18" r="2.2" stroke="{a}"/>',
    # running and made-up data
    "rehearse": '<path d="M7 4l13 8-13 8z" stroke="{a}" stroke-linecap="butt" stroke-dasharray="5 3"/>',
    "synthetic": '<path d="M10 3l1.8 5.2L17 10l-5.2 1.8L10 17l-1.8-5.2L3 10l5.2-1.8z"/>'
                 '<path d="M18 14l.9 2.1L21 17l-2.1.9L18 20l-.9-2.1L15 17l2.1-.9z" stroke="{a}"/>',
    "evoked": '<path d="M2 15h5c2 0 2.5-9 5-9s3 9 5 9h5" stroke="{a}"/><path d="M5 4v16" stroke-dasharray="2 2.5"/>',
}


def svg(body, light):
    """One icon's file: BODY with the dark ink and accents, or all in white (LIGHT)."""
    ink = "#ffffff" if light else STROKE
    colors = dict(s=ink, a="#ffffff" if light else ACCENT, r="#ffffff" if light else DANGER,
                  f="none" if light else FACE)
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 24 24" fill="none" '
            f'stroke="{ink}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">\n'
            + body.format(**colors) + '\n</svg>\n')


def main():
    root = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "analysis", "icons", "buttons")
    for light in (False, True):
        folder = os.path.join(root, "light") if light else root
        os.makedirs(folder, exist_ok=True)
        for f in os.listdir(folder):
            if f.endswith(".svg") and f[:-4] not in ICONS:
                os.remove(os.path.join(folder, f))
        for name, body in ICONS.items():
            with open(os.path.join(folder, name + ".svg"), "w", encoding="utf-8", newline="\n") as fh:
                fh.write(svg(body, light))
    print(f"{len(ICONS)} icons, dark and light, in {root}")


if __name__ == "__main__":
    main()
