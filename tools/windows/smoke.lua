-- smoke.lua - runs INSIDE the packaged FCEUX build for a fixed frame budget and
-- proves the packaged ROM really executes. The Windows build is a GUI binary,
-- so its stdout is not a reliable channel: the verdict is written to a report
-- file that the workflow reads back.
local report = os.getenv("MC_SMOKE_REPORT") or "smoke_report.txt"
local boot = io.open("smoke_boot.txt", "wb")
if boot then
  boot:write("lua started at frame " .. tostring(emu.framecount()) .. "\n")
  boot:write("report target: " .. report .. "\n")
  for i = 1, #ARGV do boot:write("argv[" .. i .. "]=" .. tostring(ARGV[i]) .. "\n") end
  boot:close()
end
local rom = emu.getrominfo and emu.getrominfo() or nil
local start = emu.framecount()
local max_frames = 600
local seen, nonzero = {}, 0
while emu.framecount() - start < max_frames do
  emu.frameadvance()
  local v = memory.readbyte(0x0010)
  seen[v] = true
  if v ~= 0 then nonzero = nonzero + 1 end
end
local distinct = 0
for _ in pairs(seen) do distinct = distinct + 1 end
local ran = emu.framecount() - start
local f = io.open(report, "wb")
f:write(string.format("frames=%d\n", ran))
f:write(string.format("distinct_ram_0010=%d\n", distinct))
f:write(string.format("nonzero_frames=%d\n", nonzero))
f:write(string.format("framecount=%d\n", emu.framecount()))
if rom and rom.getName then f:write("rom=" .. rom.getName() .. "\n") end
f:write(string.format("ok=%s\n", tostring(ran >= max_frames and distinct >= 2)))
f:close()
os.exit(0)
