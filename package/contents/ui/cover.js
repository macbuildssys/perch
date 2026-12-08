/*
 * Created on Mon Dec  7 22:55:00 2026
 *
 * @author: macbuildssys
 */

.pragma library

// The address of the picture for a song or video, as the player gives it
function resolve(url) {
    // Older versions of Spotify hand out an address that no longer works
    const text = String(url || "").replace(/^https?:\/\/open\.spotify\.com\/image\//i, "https://i.scdn.co/image/")
    return /^(https?|file|data|image):/i.test(text) || text.startsWith("/") ? text : ""
}
