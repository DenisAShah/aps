-- aps.lua: APS manuscript layout for aps-pdf and aps-docx.
-- Both formats use this one filter, so their title page and section order match.
--   1. Checks the manuscript against APS limits (messages in the render log)
--   2. Builds the title page, abstract, and repeated keywords
--   3. Moves tables, figure captions, and figures after Literature Cited
--   4. Fills in the running header

local str = pandoc.utils.stringify
local is_docx = quarto.doc.is_format("docx")
local is_latex = quarto.doc.is_format("latex")

-- ---- Small helpers ------------------------------------------------------

local function check(ok, good, bad)
  io.stderr:write(ok and ("[aps]  ok     " .. good .. "\n")
                      or ("[aps]  CHECK  " .. bad .. "\n"))
end

-- Metadata as a plain string, or nil when missing or empty
local function text(x)
  if x == nil or type(x) == "boolean" then return nil end
  local s = str(x)
  return s ~= "" and s or nil
end

-- Metadata as inlines, keeping italics
local function inl(x)
  if x == nil then return pandoc.Inlines({}) end
  local t = pandoc.utils.type(x)
  if t == "Inlines" then return x:clone() end
  if t == "Blocks" then return pandoc.utils.blocks_to_inlines(x) end
  return pandoc.Inlines(str(x))
end

local function aslist(x)
  if x == nil then return {} end
  return pandoc.utils.type(x) == "List" and x or { x }
end

local function truthy(x)
  return x == true or (x ~= nil and x ~= false and str(x) == "true")
end

-- UTF-8 aware first character and length
local function first_char(s) return s:match("^[%z\1-\127\194-\244][\128-\191]*") or "" end
local function nchar(s) return utf8.len(s) or #s end

-- A paragraph with a named Word style; an unindented paragraph in LaTeX
local function para(inlines, style)
  inlines = pandoc.Inlines(inlines)
  if is_latex then
    inlines:insert(1, pandoc.RawInline("latex", "\\noindent "))
    return pandoc.Para(inlines)
  end
  return pandoc.Div({ pandoc.Para(inlines) }, pandoc.Attr("", {}, { ["custom-style"] = style }))
end

local function newpage()
  if is_latex then return pandoc.RawBlock("latex", "\\clearpage") end
  -- A 1-pt, unnumbered paragraph that starts a page without a blank line
  return pandoc.RawBlock("openxml",
    '<w:p><w:pPr><w:pageBreakBefore/><w:suppressLineNumbers/>' ..
    '<w:spacing w:before="0" w:after="0" w:line="20" w:lineRule="exact"/>' ..
    '<w:ind w:firstLine="0"/></w:pPr></w:p>')
end

local function vspace()
  if is_latex then return pandoc.RawBlock("latex", "\\vspace{\\baselineskip}") end
  return pandoc.RawBlock("openxml", '<w:p><w:pPr><w:pStyle w:val="APSTitlePage"/></w:pPr></w:p>')
end

local function heading(s, id)
  return pandoc.Header(1, pandoc.Inlines(s), pandoc.Attr(id or "", { "unnumbered" }))
end

local function count_words(blocks)
  local n = 0
  for _ in str(pandoc.Div(blocks)):gmatch("%S+") do n = n + 1 end
  return n
end

-- ---- Title page ---------------------------------------------------------

-- "Denis A." -> "D. A.";  "Jean-Luc" -> "J.-L."
local function initials(given)
  local out = {}
  for word in given:gmatch("%S+") do
    local bits = {}
    for part in word:gmatch("[^%-]+") do bits[#bits + 1] = first_char(part) .. "." end
    out[#out + 1] = table.concat(bits, "-")
  end
  return table.concat(out, " ")
end

local function short_name(name)
  local given, family = text(name.given), text(name.family)
  if not (given and family) then return text(name.literal) or "" end
  local particle = text(name["non-dropping-particle"]) or text(name["dropping-particle"])
  return initials(given) .. " " .. (particle and particle .. " " or "") .. family
end

local USA = { USA = true, US = true, ["U.S."] = true, ["United States"] = true,
              ["United States of America"] = true }

-- Department, Division, Institution, City, State Postal code, Country
local function address(a)
  local parts = {}
  local function add(s) if s then parts[#parts + 1] = s end end
  add(text(a.department)); add(text(a.group)); add(text(a.name))
  local city = text(a.city)
  local state = text(a.region) or text(a.state)
  local zip = text(a["postal-code"])
  if state then
    add(city); add(state .. (zip and " " .. zip or ""))
  elseif city then
    add(city .. (zip and " " .. zip or ""))
  else
    add(zip)
  end
  local country = text(a.country)
  add(country and (USA[country] and "U.S.A." or country))
  return table.concat(parts, ", ")
end

local function keyword_line(meta)
  local out = pandoc.Inlines("Keywords: ")
  for i, k in ipairs(aslist(meta.keywords)) do
    if i > 1 then out:extend(pandoc.Inlines(", ")) end
    out:extend(inl(k))
  end
  return out
end

local function title_page(meta, funding)
  local authors = aslist(meta["by-author"])
  local blocks = pandoc.Blocks({})

  blocks:insert(para({ pandoc.Strong(inl(meta.title)) }, "APS Title Page"))
  blocks:insert(vspace())

  -- Number affiliations by first mention, merging repeated addresses
  local number, addresses, line, corresponding = {}, {}, pandoc.Inlines({}), {}
  for i, au in ipairs(authors) do
    local marks = {}
    for _, af in ipairs(aslist(au.affiliations)) do
      local addr = address(af)
      if not number[addr] then
        addresses[#addresses + 1] = addr
        number[addr] = #addresses
      end
      marks[#marks + 1] = tostring(number[addr])
    end
    if au.attributes and truthy(au.attributes.corresponding) then
      marks[#marks + 1] = "*"
      corresponding[#corresponding + 1] = short_name(au.name) .. "; E-mail: " .. (text(au.email) or "MISSING")
      check(text(au.email), "corresponding author has an e-mail address",
            "corresponding author has no e-mail address")
    end
    -- APS sample: "A,1,* B,2 C,3 and D4" (no comma after the last name)
    local last = i == #authors
    if i > 1 then line:extend(pandoc.Inlines(last and " and " or " ")) end
    line:extend(pandoc.Inlines((text(au.name.literal) or "") .. ((last or #authors == 2) and "" or ",")))
    if #marks > 0 then line:insert(pandoc.Superscript(table.concat(marks, ","))) end
  end
  blocks:insert(para(line, "APS Title Page"))
  blocks:insert(vspace())

  for i, addr in ipairs(addresses) do
    local l = pandoc.Inlines({ pandoc.Superscript(tostring(i)) })
    l:extend(pandoc.Inlines(addr))
    blocks:insert(para(l, "APS Title Page"))
  end
  if #corresponding > 0 then
    local l = pandoc.Inlines({ pandoc.Superscript("*") })
    l:extend(pandoc.Inlines((#corresponding > 1 and "Corresponding authors: " or "Corresponding author: ")
      .. table.concat(corresponding, "; ")))
    blocks:insert(para(l, "APS Title Page"))
  end
  check(#corresponding > 0, "corresponding author marked", "no author has 'corresponding: true'")

  blocks:insert(vspace())
  blocks:insert(para(keyword_line(meta), "APS Title Page"))
  if funding then
    blocks:insert(vspace())
    local l = pandoc.Inlines("Funding: ")
    l:extend(inl(funding))
    blocks:insert(para(l, "APS Title Page"))
  end
  return blocks
end

-- ---- Running header -----------------------------------------------------

local function xml_escape(s)
  return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function running_header(author, journal)
  if is_latex then
    local function tex(s)
      return (pandoc.write(pandoc.Pandoc({ pandoc.Plain(pandoc.Inlines(s)) }), "latex"):gsub("%s+$", ""))
    end
    quarto.doc.include_text("in-header",
      "\\renewcommand{\\apsrunningauthor}{" .. tex(author) .. "}\n" ..
      "\\renewcommand{\\apsjournal}{" .. tex(journal) .. "}")
  elseif is_docx then
    -- Word headers live in the reference document, which Pandoc reads after
    -- this filter runs. Copy the base file with the two names filled in.
    local base = quarto.utils.resolve_path("aps-base.docx")
    local target = quarto.utils.resolve_path("aps-reference.docx")
    local fh = assert(io.open(base, "rb"), "aps: cannot read " .. base)
    local archive = pandoc.zip.Archive(fh:read("a"))
    fh:close()
    local values = { APSAUTHOR = xml_escape(author), APSJOURNAL = xml_escape(journal) }
    local entries = {}
    for _, e in ipairs(archive.entries) do
      if e.path:match("^word/header%d*%.xml$") then
        e = pandoc.zip.Entry(e.path, (e:contents():gsub("APS%u+", values)))
      end
      entries[#entries + 1] = e
    end
    local out = io.open(target, "wb")
    if out then
      out:write(pandoc.zip.Archive(entries):bytestring())
      out:close()
    else
      check(false, "", "cannot write " .. target .. "; the Word header may be out of date")
    end
  end
end

-- ---- Tables and figures -------------------------------------------------

local floats = { tbl = {}, fig = {} }
local panels_of = {}    -- figure identifier -> its lettered panels
local place_at_end, final_stage = true, false

local function read_options(meta)
  local o = meta.aps or {}
  place_at_end = text(o.floats) ~= "inline"
  final_stage = text(o.stage) == "final"
end

local function caption_inlines(float)
  local c = float.caption_long
  if c == nil then return pandoc.Inlines({}) end
  local t = pandoc.utils.type(c)
  if t == "Inlines" then return c:clone() end
  if t == "Blocks" then return pandoc.utils.blocks_to_inlines(c) end
  return pandoc.utils.blocks_to_inlines({ c })
end

local function panels(float) return panels_of[float.identifier] or {} end

-- Word only: gt writes its own Word XML (10-pt Calibri, single-spaced, grey grid).
-- Restyle it as 12-pt Arial, double-spaced, with black horizontal rules only.
local function restyle_gt(raw)
  if raw.format ~= "openxml" or not raw.text:find("<w:tbl[ >]") then return nil end
  local x = raw.text
  x = x:gsub('"Calibri"', '"Arial"')
  x = x:gsub('<w:sz w:val="20"%s*/>', '<w:sz w:val="24"/>')
  x = x:gsub('<w:spacing w:before="0" w:after="60"%s*/>',
             '<w:spacing w:before="0" w:after="0" w:line="480" w:lineRule="auto"/>')
  x = x:gsub("<w:tcBorders>(.-)</w:tcBorders>", function(borders)
    local keep = ""
    for side, attrs in borders:gmatch("<w:(%a+)( [^>]*)>") do
      -- gt gives a width to its header rules but not to its cell grid
      if (side == "top" or side == "bottom") and attrs:find('w:sz="') then
        keep = keep .. "<w:" .. side .. ' w:val="single" w:sz="8" w:space="0" w:color="000000"/>'
      end
    end
    return "<w:tcBorders>" .. keep .. "</w:tcBorders>"
  end)
  -- Put the table properties in the order Word's schema requires
  x = x:gsub("<w:tblPr>(.-)</w:tblPr>", function(props)
    local width = props:match("<w:tblW .-</w:tblW>") or '<w:tblW w:type="auto" w:w="0"/>'
    local look = props:match("<w:tblLook .-</w:tblLook>") or ""
    return "<w:tblPr>" .. width .. '<w:tblCellMar><w:left w:w="60" w:type="dxa"/>' ..
      '<w:right w:w="60" w:type="dxa"/></w:tblCellMar>' .. look .. "</w:tblPr>"
  end)
  x = x:gsub("(<w:spacing [^>]*/>)(%s*)(<w:keepNext%s*/>)", "%3%2%1")
  x = x:gsub("<w:tcPr>(.-)</w:tcPr>", function(props)
    local first = ""
    for _, tag in ipairs({ "gridSpan", "vMerge" }) do
      props = props:gsub("<w:" .. tag .. "[ />][^>]*>", function(e)
        first = first .. (e:match("/>$") and e or e:gsub(">$", "/>"))
        return ""
      end):gsub("</w:" .. tag .. ">", "")
    end
    return "<w:tcPr>" .. first .. props .. "</w:tcPr>"
  end)
  -- gt leaves out the required column grid; count columns from the widest row
  if not x:find("<w:tblGrid") then
    local ncol = 1
    for row in x:gmatch("<w:tr>.-</w:tr>") do
      local n = 0
      for cell in row:gmatch("<w:tc>.-</w:tc>") do
        n = n + tonumber(cell:match('<w:gridSpan w:val="(%d+)"') or 1)
      end
      ncol = math.max(ncol, n)
    end
    local col = '<w:gridCol w:w="' .. math.floor(9360 / ncol) .. '"/>'
    x = x:gsub("</w:tblPr>", "</w:tblPr><w:tblGrid>" .. col:rep(ncol) .. "</w:tblGrid>", 1)
  end
  raw.text = x
  return raw
end

-- Word only: caption and content as ordinary paragraphs. Quarto's default puts
-- them in a layout table, which centers every column of the inner table.
local function word_float(float, label, caption, below)
  local content = pandoc.Blocks(quarto.utils.as_blocks(float.content)):walk({ RawBlock = restyle_gt })
  local blocks = pandoc.Blocks({})
  local line = pandoc.Inlines(label)
  if caption and #caption > 0 then
    line:insert(pandoc.Space())
    line:extend(caption)
  end
  if below then
    blocks:extend(content)
    blocks:insert(para(line, "APS Figure Caption"))
  else
    blocks:insert(para(line, "Table Caption"))
    blocks:extend(content)
  end
  return pandoc.Div(blocks, pandoc.Attr(float.identifier))
end

local function collect(float, node)
  if float.parent_id then                       -- panel: stays with its figure
    panels_of[float.parent_id] = panels_of[float.parent_id] or {}
    table.insert(panels_of[float.parent_id], float)
    return nil
  end
  local kind = (float.identifier or ""):match("^(%a+)%-")
  if not floats[kind] then return nil end
  if not (place_at_end or final_stage) then     -- inline: leave it where it is
    if not (is_docx and #panels(float) == 0 and float.order) then return nil end
    local label = (kind == "tbl" and "Table " or "Fig. ") .. float.order.order .. "."
    return word_float(float, label, caption_inlines(float), kind == "fig")
  end
  table.insert(floats[kind], { data = float, node = node })
  return {}
end

local function end_matter()
  local blocks = pandoc.Blocks({})
  for i, t in ipairs(floats.tbl) do
    local n = t.data.order and t.data.order.order or i
    blocks:insert(newpage())
    if is_docx and #panels(t.data) == 0 then
      blocks:insert(word_float(t.data, "Table " .. n .. ".", caption_inlines(t.data)))
    else
      blocks:insert(t.node)
    end
  end
  if #floats.fig == 0 then return blocks end

  blocks:insert(newpage())
  blocks:insert(heading("Figure Captions", "figure-captions"))
  for i, item in ipairs(floats.fig) do
    local f = item.data
    local n = f.order and f.order.order or i
    local cap = pandoc.Inlines({})
    -- Without the images, cross-references need a target on the caption page
    if final_stage and is_latex then
      local tex = "\\refstepcounter{figure}\\label{" .. f.identifier .. "}"
      for j, p in ipairs(panels(f)) do
        tex = tex .. "{\\makeatletter\\def\\@currentlabel{" .. n .. string.char(64 + j) ..
              "}\\makeatother\\label{" .. p.identifier .. "}}"
      end
      cap:insert(pandoc.RawInline("latex", tex))
    end
    cap:extend(pandoc.Inlines("Fig. " .. n .. ". "))
    cap:extend(caption_inlines(f))
    for j, p in ipairs(panels(f)) do
      local pc = caption_inlines(p)
      if #pc > 0 then
        cap:extend(pandoc.Inlines(" (" .. string.char(64 + j) .. ") "))
        cap:extend(pc)
      end
    end
    local block = para(cap, "APS Figure Caption")
    if final_stage and not is_latex then block = pandoc.Div({ block }, pandoc.Attr(f.identifier)) end
    blocks:insert(block)
  end

  if not final_stage then
    for i, f in ipairs(floats.fig) do
      -- Blank caption, so only "Fig. n" prints; Quarto drops a truly empty one
      f.data.caption_long = pandoc.Plain(is_latex and { pandoc.RawInline("latex", "\\relax{}") }
        or { pandoc.Str("\u{200b}") })
      local n = f.data.order and f.data.order.order or i
      blocks:insert(newpage())
      if is_docx and #panels(f.data) == 0 then
        blocks:insert(word_float(f.data, "Fig. " .. n .. ".", nil, true))
      else
        blocks:insert(f.node)
      end
    end
  end
  return blocks
end

-- ---- Assemble the manuscript --------------------------------------------

local function build(doc)
  local meta, opts = doc.meta, doc.meta.aps or {}
  local authors = aslist(meta["by-author"])
  io.stderr:write("\n[aps]  Manuscript checks\n")

  local title_n = nchar(text(meta.title) or "")
  check(title_n > 0 and title_n <= 150, "title is " .. title_n .. " characters (limit 150)",
        "title is " .. title_n .. " characters (must be 1 to 150)")
  local nk = #aslist(meta.keywords)
  check(nk >= 3 and nk <= 10, nk .. " keywords (3 to 10)", nk .. " keywords (APS asks for 3 to 10)")

  local journal = text(opts.journal)
    or (type(meta.citation) == "table" and text(meta.citation["container-title"]))
  check(journal, "journal: " .. (journal or ""), "no journal; set 'aps: journal:'")
  local author = text(opts["running-author"]) or (authors[1] and text(authors[1].name.literal)) or ""
  running_header(author, journal or "Journal Name")

  local out = title_page(meta, opts.funding)

  local abstract = meta.abstract
  if text(abstract) then
    local ab = pandoc.utils.type(abstract) == "Blocks" and abstract
      or pandoc.Blocks({ pandoc.Para(inl(abstract)) })
    local words = count_words(ab)
    check(words <= 250, "abstract is " .. words .. " words (limit 250)",
          "abstract is " .. words .. " words (limit 250)")
    check(#ab == 1, "abstract is one paragraph", "abstract has " .. #ab .. " paragraphs (APS allows one)")
    out:insert(newpage())
    out:insert(heading("Abstract", "abstract"))
    for _, b in ipairs(ab) do out:insert(para(inl(pandoc.Blocks({ b })), "APS Abstract")) end
    out:insert(para(keyword_line(meta), "APS Abstract"))
  else
    check(false, "", "no abstract")
  end

  -- Whatever level the draft starts at (# or ##), the top level becomes 1
  local top, notes, has_refs, last_heading = 9, 0, false, nil
  doc.blocks:walk({
    Header = function(h) top = math.min(top, h.level); last_heading = str(h) end,
    Note = function() notes = notes + 1 end,
    Div = function(d) if d.identifier == "refs" then has_refs = true end end
  })
  check(notes == 0, "no text footnotes", notes .. " text footnote(s); APS does not permit them")
  local body = doc.blocks:walk({
    Header = function(h) h.level = h.level - top + 1; return h end,
    -- Drop the blank paragraphs left where figures and tables were
    Para = function(p)
      if #p.content > 0 and str(p):gsub("\u{a0}", ""):match("^%s*$")
         and not p.content:find_if(function(x) return x.t ~= "Str" and x.t ~= "Space" end) then
        return {}
      end
    end,
    -- Panels are cited as "Fig. 2A", not "Fig. 2 (A)"
    Link = function(l)
      if not l.target:match("^#fig%-") then return nil end
      local before, letter = str(l):match("^(.*%d)[%s\u{a0}]*%((%u)%)$")
      if before then l.content = { pandoc.Str(before .. letter) }; return l end
    end
  })
  out:extend(body)

  -- Place the reference list explicitly so tables can follow it
  if not has_refs and meta.bibliography then
    -- Reuse the draft's own heading when it is the last one
    local titled = last_heading == "Literature Cited" or last_heading == "References"
    if not titled then out:insert(heading("Literature Cited", "literature-cited")) end
    out:insert(pandoc.Div({}, pandoc.Attr("refs")))
  end
  out:extend(end_matter())
  doc.blocks = out

  -- The filter has written these; stop Word output from printing them again
  if is_docx then
    for _, k in ipairs({ "title", "subtitle", "author", "authors", "date", "abstract", "abstract-title" }) do
      meta[k] = nil
    end
  end
  doc.meta = meta
  io.stderr:write("\n")
  return doc
end

if not (is_docx or is_latex) then return {} end

return {
  { Meta = read_options },
  { FloatRefTarget = collect },
  { Pandoc = build }
}
