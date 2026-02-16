# libvips HEIC Buffer Loading Bug

Minimal reproduction of a libvips bug when loading images via the generic foreign buffer loader.

## Usage

```bash
docker build -t libvips-bug . && docker run libvips-bug
```
