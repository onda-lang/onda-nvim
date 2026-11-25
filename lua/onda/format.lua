-- The CLI formats in place. Use a private copy so manual formatting also
-- works before the buffer has been saved.
return function(bufnr, exec_path)
  local tick = vim.api.nvim_buf_get_changedtick(bufnr)
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  -- Neovim represents both an empty buffer and one blank line as { "" }.
  if #lines == 1 and lines[1] == "" and vim.api.nvim_buf_call(bufnr, function()
    return vim.fn.line2byte(2) == -1
  end) then
    return
  end
  local path = vim.fn.tempname() .. ".onda"
  local eol = vim.bo[bufnr].endofline
  local ok, formatted = pcall(function()
    if vim.fn.writefile(lines, path, eol and "" or "b") ~= 0 then
      error("Could not write formatter input", 0)
    end
    local result = vim.system({ exec_path, "fmt", path }, { text = true }):wait(5000)
    if result.code ~= 0 then
      local detail = vim.trim(result.stderr or "")
      error(detail ~= "" and detail or ("Formatter exited with code " .. result.code), 0)
    end
    return vim.fn.readfile(path, "b")
  end)
  vim.fn.delete(path)
  if not ok then
    error(formatted, 0)
  end

  if not vim.api.nvim_buf_is_valid(bufnr) or vim.api.nvim_buf_get_changedtick(bufnr) ~= tick then
    return
  end
  if #formatted == 1 and formatted[1] == "" then
    vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, {})
    return
  end
  local formatted_eol = #formatted > 1 and formatted[#formatted] == ""
  if formatted_eol then
    table.remove(formatted)
  end
  if eol ~= formatted_eol then
    vim.bo[bufnr].endofline = formatted_eol
    vim.bo[bufnr].modified = true
  end
  if vim.deep_equal(lines, formatted) then
    return
  end

  -- Apply changed hunks from the end to keep marks on untouched lines.
  local before = table.concat(lines, "\n") .. "\n"
  local after = table.concat(formatted, "\n") .. "\n"
  local diff = vim.text and vim.text.diff or vim.diff
  local hunks = diff(before, after, { result_type = "indices" })
  for i = #hunks, 1, -1 do
    local start, count, target, length = unpack(hunks[i])
    local first = count == 0 and start or start - 1
    local replacement = vim.list_slice(formatted, target, target + length - 1)
    if count == length then
      -- Update lines in place to retain their Vim marks on Neovim 0.10 too.
      if vim.fn.setbufline(bufnr, start, replacement) ~= 0 then
        error("Could not update the Onda buffer", 0)
      end
    else
      vim.api.nvim_buf_set_lines(bufnr, first, first + count, false, replacement)
    end
  end
end
