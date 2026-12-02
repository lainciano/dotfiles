-- Prévia de documentos (docx, odt, epub, rtf...) como texto, via pandoc.
-- Mesma ideia do plugin `piper`, só que fixo em um comando.

local M = {}

function M:peek(job)
	local child = Command("pandoc")
		:arg({ "-t", "plain", "--wrap=none", tostring(job.file.url) })
		:stdout(Command.PIPED)
		:stderr(Command.NULL)
		:spawn()

	if not child then
		return ya.preview_widget(job, ui.Text("pandoc não encontrado"):area(job.area))
	end

	local limit = job.area.h
	local i, lines = 0, ""
	repeat
		local next, event = child:read_line()
		if event == 0 then
			lines = lines .. next
		elseif event ~= 1 then
			break
		end
		i = i + 1
	until i >= job.skip + limit

	child:start_kill()
	if job.skip > 0 and i < job.skip + limit then
		ya.emit("peek", { math.max(0, i - limit), only_if = job.file.url, upper_bound = true })
	else
		lines = lines:gsub("\t", string.rep(" ", rt.preview.tab_size))
		ya.preview_widget(job, ui.Text.parse(lines):area(job.area))
	end
end

function M:seek(job)
	local h = cx.active.current.hovered
	if h and h.url == job.file.url then
		ya.emit("peek", {
			math.max(0, cx.active.preview.skip + job.units),
			only_if = job.file.url,
		})
	end
end

return M
