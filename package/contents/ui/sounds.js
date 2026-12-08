/*
 * Created on Tue Dec  8 00:30:00 2026
 *
 * @author: macbuildssys
 */

.pragma library

// Which sound streams belong to which player, so each can be muted on its own.
// A player is {pids, names}, and so is a stream, whose pids also hold the
// processes that started it: browsers often play sound from a helper process

function plain(name) {
    return String(name || "").toLowerCase().replace(/\.desktop$/, "").replace(/[^a-z0-9]/g, "")
}

function share(first, second) {
    return first.some(value => value && second.indexOf(value) >= 0)
}

// Gives the stream numbers for every player, and the streams nobody claimed
function assign(players, streams) {
    const owned = players.map(() => [])
    const taken = streams.map(() => false)
    const claim = test => streams.forEach((stream, s) => {
        if (taken[s])
            return
        const p = players.findIndex(player => test(player, stream))
        if (p >= 0) {
            owned[p].push(s)
            taken[s] = true
        }
    })
    // The process is certain, the name is the next best thing
    claim((player, stream) => share(player.pids, stream.pids))
    claim((player, stream) => share(player.names.map(plain), stream.names.map(plain)))
    return { owned: owned, rest: streams.map((stream, s) => s).filter(s => !taken[s]) }
}
