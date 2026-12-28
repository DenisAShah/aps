-- word-panels.lua: keep lettered panels inside their columns in Word.
-- Quarto sizes a panel as a share of the full text width, but the Word table
-- cell that holds it is slightly narrower, so Word clips the right edge.
-- This runs after Quarto has laid out the panels and shrinks them by 10%.

if not quarto.doc.is_format("docx") then return {} end

local function shrink(img)
  for _, k in ipairs({ "width", "height" }) do
    local n, unit = (img.attributes[k] or ""):match("^([%d%.]+)(%a+)$")
    if n then img.attributes[k] = string.format("%.3f%s", tonumber(n) * 0.9, unit) end
  end
  return img
end

-- Quarto inserts a second set of paragraph properties in the captions of panel
-- figures, which is not valid Word XML. Apply a caption style normally instead.
local function clean_caption(style)
  return function(p)
    local found = false
    local content = p.content:walk({ RawInline = function(r)
      if r.format == "openxml" and r.text:find('"ImageCaption"', 1, true) then found = true; return {} end
    end })
    if found then
      return pandoc.Div({ pandoc.Para(content) }, pandoc.Attr("", {}, { ["custom-style"] = style }))
    end
  end
end

-- Nested layout tables would write the alignment twice; the style already sets it
local function clear_alignment(t)
  for i, spec in ipairs(t.colspecs) do t.colspecs[i] = { pandoc.AlignDefault, spec[2] } end
  for _, body in ipairs(t.bodies) do
    for _, row in ipairs(body.body) do
      for _, cell in ipairs(row.cells) do cell.alignment = pandoc.AlignDefault end
    end
  end
  return t
end

local function has_image(t)
  local found = false
  t:walk({ Image = function() found = true end })
  return found
end

return { {
  traverse = "topdown",
  Table = function(t)
    if not has_image(t) then return nil end
    local caption = clean_caption("Image Caption")
    t = t:walk({ Image = shrink, Para = caption, Plain = caption, Table = clear_alignment })
    return clear_alignment(t), false
  end,
  Para = clean_caption("APS Figure Caption")
} }
