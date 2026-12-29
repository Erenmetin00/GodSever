"""Removes animation channels that say nothing: scale, and places of bones that never leave their joint.

Blender's exporter always writes all three channels of a bone. Fewer tracks mean less work per frame in the game."""
import json
import struct
from pathlib import Path

JSON_CHUNK, BIN_CHUNK = 0x4E4F534A, 0x004E4942


def slim(path, moving_bones):
    data = Path(path).read_bytes()
    size = struct.unpack_from("<I", data, 12)[0]
    document = json.loads(data[20:20 + size])
    binary = data[20 + size + 8:]
    names = [node.get("name") for node in document["nodes"]]
    for animation in document["animations"]:
        kept = [channel for channel in animation["channels"] if channel["target"]["path"] == "rotation"
                or (channel["target"]["path"] == "translation" and names[channel["target"]["node"]] in moving_bones)]
        used = sorted({channel["sampler"] for channel in kept})
        for channel in kept:
            channel["sampler"] = used.index(channel["sampler"])
        animation["channels"] = kept
        animation["samplers"] = [animation["samplers"][index] for index in used]
    _write(path, document, binary)


def _references(document):
    """Every place in the file that names an accessor, as (container, key)."""
    for animation in document["animations"]:
        for sampler in animation["samplers"]:
            yield sampler, "input"
            yield sampler, "output"
    for mesh in document["meshes"]:
        for primitive in mesh["primitives"]:
            yield primitive, "indices"
            for name in primitive["attributes"]:
                yield primitive["attributes"], name
    for skin in document["skins"]:
        yield skin, "inverseBindMatrices"


def _write(path, document, binary):
    used = sorted({container[key] for container, key in _references(document)})
    for container, key in _references(document):
        container[key] = used.index(container[key])
    document["accessors"] = [document["accessors"][index] for index in used]
    views, packed = [], bytearray()
    place = {}
    for accessor in document["accessors"]:
        old = accessor["bufferView"]
        if old not in place:
            view = dict(document["bufferViews"][old])
            start = view.get("byteOffset", 0)
            content = binary[start:start + view["byteLength"]]
            view["byteOffset"] = len(packed)
            packed += content + b"\0" * (-len(content) % 4)
            place[old] = len(views)
            views.append(view)
        accessor["bufferView"] = place[old]
    document["bufferViews"] = views
    document["buffers"][0]["byteLength"] = len(packed)
    text = json.dumps(document, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    total = 12 + 8 + len(text) + 8 + len(packed)
    Path(path).write_bytes(struct.pack("<4sII", b"glTF", 2, total) + struct.pack("<II", len(text), JSON_CHUNK) + text
                           + struct.pack("<II", len(packed), BIN_CHUNK) + bytes(packed))
