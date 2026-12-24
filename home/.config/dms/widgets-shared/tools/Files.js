.pragma library

// The address of a file, whatever is in its name.
function url(path) {
    return "file://" + path.split("/").map(encodeURIComponent).join("/");
}
