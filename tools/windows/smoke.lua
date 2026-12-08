-- smoke.lua - run inside the packaged FCEUX build for a fixed number of
-- frames and prove the ROM really executes (frame counter + RAM activity).
local start = emu.framecount()
local f = io.open(ARGV and ARGV[1] or "smoke_report.txt", "wb")
local max_frames = 600
local seen = {}
while emu.framecount() - start < max_frames do
  emu.frameadvance()
  seen[memory.readbyte(0x0010)] = true
end
local distinct = 0
for _ in pairs(seen) do distinct = distinct + 1 end
local line = string.format("frames=%d framecount_lo_distinct=%d\n",
                            emu.framecount() - start, distinct)
f:write(line)
f:close()
print("SMOKE " .. line)
os.exit(0)
