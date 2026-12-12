-- Spreads long work over several frames. A job is a function that does one step per call
-- and returns true when it is finished.

FrameQueue = {}

--- Time the queue may use in one frame.
FrameQueue.BUDGET_SEC = 0.002

local jobs = {}

--- Adds a job. A job with the same name that still waits or runs is replaced.
function FrameQueue.add(name, step, onFinished)
    local job = { name = name, step = step, onFinished = onFinished }
    for i, other in ipairs(jobs) do
        if other.name == name then
            jobs[i] = job
            return
        end
    end
    table.insert(jobs, job)
end

function FrameQueue.isRunning(name)
    for _, job in ipairs(jobs) do
        if job.name == name then
            return true
        end
    end
    return false
end

local function runStep()
    local job = jobs[1]
    if job.step() then
        table.remove(jobs, 1)
        if job.onFinished ~= nil then
            job.onFinished()
        end
    end
end

function FrameQueue.update()
    if #jobs == 0 then
        return
    end
    local startTime = getTimeSec()
    repeat
        runStep()
    until #jobs == 0 or getTimeSec() - startTime >= FrameQueue.BUDGET_SEC
end

--- Finishes everything at once, the savegame must not miss a file.
function FrameQueue.flush()
    while #jobs > 0 do
        runStep()
    end
end

function FrameQueue.clear()
    jobs = {}
end
