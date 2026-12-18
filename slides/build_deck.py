"""Builds the session deck: "The UI Is the AI: Rich Salesforce experiences inside Slack with HXL".

Run:  ./.venv/bin/python build_deck.py
Output: The-UI-Is-the-AI.pptx (upload to Google Drive and open with Google Slides).
"""
from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.dml import MSO_LINE_DASH_STYLE
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
from pptx.util import Inches, Pt

# Colours: Salesforce navy and blue, Slack aubergine, status colours
NAVY = RGBColor(0x03, 0x2D, 0x60)
BLUE = RGBColor(0x01, 0x76, 0xD3)
AUBERGINE = RGBColor(0x4A, 0x15, 0x4B)
GREEN = RGBColor(0x2E, 0x84, 0x4A)
AMBER = RGBColor(0xDD, 0x7A, 0x01)
RED = RGBColor(0xBA, 0x05, 0x17)
INK = RGBColor(0x18, 0x18, 0x18)
MUTED = RGBColor(0x5C, 0x5C, 0x5C)
LINE = RGBColor(0xD8, 0xDD, 0xE6)
PANEL = RGBColor(0xF3, 0xF6, 0xFA)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)
CODE_BG = RGBColor(0x1E, 0x24, 0x33)
CODE_FG = RGBColor(0xE6, 0xED, 0xF3)

FONT = "Arial"
MONO = "Courier New"
FOOTER = "The UI Is the AI  ·  HXL in Slack"

prs = Presentation()
prs.slide_width = Inches(13.333)
prs.slide_height = Inches(7.5)
BLANK = prs.slide_layouts[6]
slide_no = 0


# ---------- helpers ----------

def text_box(slide, left, top, width, height, paragraphs, align=PP_ALIGN.LEFT, anchor=MSO_ANCHOR.TOP):
    """paragraphs: list of (text, size, bold, color) or (text, size, bold, color, font)."""
    box = slide.shapes.add_textbox(Inches(left), Inches(top), Inches(width), Inches(height))
    tf = box.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = anchor
    tf.margin_left = tf.margin_right = Inches(0.05)
    tf.margin_top = tf.margin_bottom = Inches(0.03)
    for i, para in enumerate(paragraphs):
        text, size, bold, color = para[:4]
        font = para[4] if len(para) > 4 else FONT
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.alignment = align
        p.space_after = Pt(6)
        run = p.add_run()
        run.text = text
        run.font.size = Pt(size)
        run.font.bold = bold
        run.font.color.rgb = color
        run.font.name = font
    return box


def rect(slide, left, top, width, height, fill=WHITE, line=LINE, radius=0.08, line_width=1.0, shape=MSO_SHAPE.ROUNDED_RECTANGLE):
    s = slide.shapes.add_shape(shape, Inches(left), Inches(top), Inches(width), Inches(height))
    s.shadow.inherit = False
    if fill is None:
        s.fill.background()
    else:
        s.fill.solid()
        s.fill.fore_color.rgb = fill
    if line is None:
        s.line.fill.background()
    else:
        s.line.color.rgb = line
        s.line.width = Pt(line_width)
    if shape == MSO_SHAPE.ROUNDED_RECTANGLE:
        s.adjustments[0] = radius
    s.text_frame.margin_left = s.text_frame.margin_right = Inches(0.12)
    return s


def shape_text(s, paragraphs, align=PP_ALIGN.LEFT, anchor=MSO_ANCHOR.TOP):
    tf = s.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = anchor
    for i, para in enumerate(paragraphs):
        text, size, bold, color = para[:4]
        font = para[4] if len(para) > 4 else FONT
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.alignment = align
        p.space_after = Pt(4)
        run = p.add_run()
        run.text = text
        run.font.size = Pt(size)
        run.font.bold = bold
        run.font.color.rgb = color
        run.font.name = font


def card(slide, left, top, width, height, title, body, accent=BLUE, fill=WHITE, title_size=16, body_size=13):
    rect(slide, left, top, width, height, fill=fill)
    bar = rect(slide, left + 0.2, top + 0.2, 0.6, 0.08, fill=accent, line=None, radius=0.5)
    text_box(slide, left + 0.15, top + 0.38, width - 0.3, 0.5, [(title, title_size, True, NAVY)])
    text_box(slide, left + 0.15, top + 0.9, width - 0.3, height - 1.0, [(body, body_size, False, MUTED)])
    return bar


def arrow(slide, left, top, width=0.35, height=0.35, color=BLUE):
    a = slide.shapes.add_shape(MSO_SHAPE.RIGHT_ARROW, Inches(left), Inches(top), Inches(width), Inches(height))
    a.shadow.inherit = False
    a.fill.solid()
    a.fill.fore_color.rgb = color
    a.line.fill.background()
    return a


def placeholder(slide, left, top, width, height, label):
    s = rect(slide, left, top, width, height, fill=PANEL, line=BLUE, radius=0.04, line_width=1.5)
    s.line.dash_style = MSO_LINE_DASH_STYLE.DASH
    shape_text(s, [("SCREENSHOT", 11, True, BLUE), (label, 14, False, MUTED)],
               align=PP_ALIGN.CENTER, anchor=MSO_ANCHOR.MIDDLE)
    return s


def bullets(slide, left, top, width, height, items, size=18, color=INK, gap=10):
    box = slide.shapes.add_textbox(Inches(left), Inches(top), Inches(width), Inches(height))
    tf = box.text_frame
    tf.word_wrap = True
    for i, item in enumerate(items):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.space_after = Pt(gap)
        if isinstance(item, tuple):
            head, rest = item
            r1 = p.add_run()
            r1.text = "•  " + head
            r1.font.bold = True
            r1.font.size = Pt(size)
            r1.font.color.rgb = NAVY
            r1.font.name = FONT
            r2 = p.add_run()
            r2.text = "  " + rest
            r2.font.size = Pt(size)
            r2.font.color.rgb = color
            r2.font.name = FONT
        else:
            r = p.add_run()
            r.text = "•  " + item
            r.font.size = Pt(size)
            r.font.color.rgb = color
            r.font.name = FONT
    return box


def new_slide(kicker, title, notes, dark=False):
    global slide_no
    slide_no += 1
    slide = prs.slides.add_slide(BLANK)
    if dark:
        slide.background.fill.solid()
        slide.background.fill.fore_color.rgb = NAVY
    if kicker:
        text_box(slide, 0.6, 0.35, 12, 0.4, [(kicker.upper(), 12, True, BLUE if not dark else RGBColor(0x90, 0xD0, 0xFE))])
    if title:
        text_box(slide, 0.6, 0.7, 12.1, 1.0, [(title, 32, True, NAVY if not dark else WHITE)])
    if not dark:
        text_box(slide, 0.6, 7.0, 8, 0.3, [(FOOTER, 10, False, MUTED)])
        text_box(slide, 12.0, 7.0, 0.8, 0.3, [(str(slide_no), 10, False, MUTED)], align=PP_ALIGN.RIGHT)
    slide.notes_slide.notes_text_frame.text = notes
    return slide


def mock_scorecard(slide, left, top, width=5.6):
    """A simple drawn mock-up of the Deal Scorecard card (not a screenshot)."""
    rect(slide, left, top, width, 4.5, fill=WHITE, line=LINE, radius=0.04)
    text_box(slide, left + 0.2, top + 0.15, width - 1.6, 0.3, [("Deal scorecard · Acme Corporation", 10, False, MUTED)])
    text_box(slide, left + 0.2, top + 0.4, width - 1.6, 0.4, [("Acme Corporation - Platform Expansion", 14, True, INK)])
    text_box(slide, left + 0.2, top + 0.78, width - 1.6, 0.3, [("Proposal/Price Quote · Closes 3 Jan 2027", 10, False, MUTED)])
    badge = rect(slide, left + width - 1.3, top + 0.2, 1.05, 0.32, fill=RGBColor(0xFE, 0xF1, 0xE0), line=AMBER, radius=0.5)
    shape_text(badge, [("At Risk", 10, True, AMBER)], align=PP_ALIGN.CENTER, anchor=MSO_ANCHOR.MIDDLE)
    text_box(slide, left + width - 1.3, top + 0.5, 1.05, 0.6, [("70", 28, True, INK)], align=PP_ALIGN.CENTER)
    rect(slide, left + 0.2, top + 1.2, width - 0.4, 0.14, fill=LINE, line=None, radius=0.5)
    rect(slide, left + 0.2, top + 1.2, (width - 0.4) * 0.7, 0.14, fill=AMBER, line=None, radius=0.5)
    tiles = [("Weighted value", "$187,500", "$250K at 75%"), ("Closes in", "21 days", "3 Jan 2027"),
             ("Pipeline share", "56%", "Largest deal"), ("Account history", "$40,000", "Won before")]
    tile_w = (width - 0.4 - 0.3) / 4
    for i, (cap, val, sub) in enumerate(tiles):
        x = left + 0.2 + i * (tile_w + 0.1)
        rect(slide, x, top + 1.5, tile_w, 1.05, fill=PANEL if i else RGBColor(0xEA, 0xF5, 0xFE), line=LINE, radius=0.08)
        text_box(slide, x + 0.05, top + 1.55, tile_w - 0.1, 0.25, [(cap, 8, False, MUTED)])
        text_box(slide, x + 0.05, top + 1.8, tile_w - 0.1, 0.35, [(val, 13, True, INK)])
        text_box(slide, x + 0.05, top + 2.15, tile_w - 0.1, 0.3, [(sub, 8, False, MUTED)])
    text_box(slide, left + 0.2, top + 2.7, width - 0.4, 0.3, [("Buying committee: 3 of 3 key roles covered", 9, False, MUTED)])
    rect(slide, left + 0.2, top + 2.98, width - 0.4, 0.1, fill=BLUE, line=None, radius=0.5)
    text_box(slide, left + 0.2, top + 3.15, width - 0.4, 0.3, [("▾ Why the score is 70     ▸ Buying committee     ▸ Open tasks", 9, False, INK)])
    for i, (label, primary) in enumerate([("Request 10% · 3 years", True), ("Draft follow-up", False), ("Open in Salesforce", False)]):
        bw = 1.65
        b = rect(slide, left + 0.2 + i * (bw + 0.1), top + 3.7, bw, 0.4,
                 fill=BLUE if primary else WHITE, line=BLUE, radius=0.3)
        shape_text(b, [(label, 9, True, WHITE if primary else BLUE)], align=PP_ALIGN.CENTER, anchor=MSO_ANCHOR.MIDDLE)


# ---------- slides ----------
