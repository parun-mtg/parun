// The data directory the wasm module mounts, filled from archives: what the web
// client's engine (engine.js) and the Manabrew one (manabrew.js) share.
import { Directory, File, OpenDirectory, wasi as defs } from "./browser_wasi_shim/index.js";

// A ustar archive's files as nested directories: a Map of name to File or Map.
// File copies the bytes it is given, so none keeps the archive.
export function untar(bytes) {
  const tree = new Map();
  const text = (start, length) => new TextDecoder().decode(bytes.subarray(start, start + length)).replace(/\0.*$/s, "");
  for (let at = 0; at + 512 <= bytes.length && bytes[at] !== 0; ) {
    const prefix = text(at + 345, 155);
    const path = (prefix ? `${prefix}/` : "") + text(at, 100);
    const size = parseInt(text(at + 124, 12), 8) || 0;
    const type = text(at + 156, 1);
    const names = path.split("/").filter((name) => name !== "");
    let parent = tree;
    for (const name of names.slice(0, -1)) {
      if (!parent.has(name)) parent.set(name, new Map());
      parent = parent.get(name);
    }
    const last = names[names.length - 1];
    if (type === "5") {
      if (!parent.has(last)) parent.set(last, new Map());
    } else if (type === "0" || type === "") {
      parent.set(last, new File(bytes.subarray(at + 512, at + 512 + size), { readonly: true }));
    }
    at += 512 + Math.ceil(size / 512) * 512;
  }
  return tree;
}

// The shim copies a directory's whole listing to read each entry, quadratic
// over a large directory, so each opened directory copies it once. A chunk
// merged in later reaches a directory opened afresh; only the root stays
// open, and its copy is reset by whoever merges (engine.js).
const readdirSingle = OpenDirectory.prototype.fd_readdir_single;
OpenDirectory.prototype.fd_readdir_single = function (cookie) {
  if (cookie < 2n) return readdirSingle.call(this, cookie);
  this.listing ??= Array.from(this.dir.contents.entries());
  if (cookie >= BigInt(this.listing.length) + 2n) return { ret: 0, dirent: null };
  const [name, entry] = this.listing[Number(cookie - 2n)];
  return { ret: 0, dirent: new defs.Dirent(cookie + 1n, entry.ino, name, entry.stat().filetype) };
};

// A tree from untar merged into a mounted directory: a directory both hold
// is merged, anything else set.
export function merge(dir, tree) {
  for (const [name, node] of tree) {
    if (node instanceof Map) {
      let sub = dir.contents.get(name);
      if (!(sub instanceof Directory)) {
        sub = new Directory(new Map());
        sub.parent = dir;
        dir.contents.set(name, sub);
      }
      merge(sub, node);
    } else dir.contents.set(name, node);
  }
}

// Takes a merged tree's files out again, and the directories that leaves empty.
export function unmerge(dir, tree) {
  for (const [name, node] of tree) {
    const held = dir.contents.get(name);
    if (node instanceof Map) {
      if (!(held instanceof Directory)) continue;
      unmerge(held, node);
      if (held.contents.size === 0) dir.contents.delete(name);
    } else if (held === node) dir.contents.delete(name);
  }
}

// A gzipped archive's bytes, from the response that fetched it.
export async function gunzip(archive) {
  if (!archive.ok) throw new Error(`${archive.url}: ${archive.status}`);
  return new Uint8Array(await new Response(archive.body.pipeThrough(new DecompressionStream("gzip"))).arrayBuffer());
}
