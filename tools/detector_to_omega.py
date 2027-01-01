"""Turns an Ultralytics YOLO26 detector (.pt) into a file for the network runner in src/gpu/nn.om.

python detector_to_omega.py <detector.pt> <out.safetensors> [side]

It is needed once per detector. The result holds the weights and a list of steps of 16 whole numbers:
  0 sizes: numbers of working memory, numbers of weights, side of the picture, classes, numbers per mask
  1 convolution: k, then the push constants of emit_nn_conv
  2 addition, 4 largest of 5 x 5, 5 twice the size, 6 the same with weights, 7 product of matrices, 8 softmax:
    threads, then the push constants of the kernel
  3 copy: from, to, numbers
  9 result: kind (1 boxes, 2 classes, 3 numbers of masks, 4 masks), offset, channels, height, width, pixels per place
"""
import json
import re
import shutil
import struct
import sys
import tempfile
from pathlib import Path

import numpy as np

HEAD = re.compile(r"/(?:one2one_)?cv([234])\.(\d)/.*\.2/Conv$")


class Tensor:
    """Numbers in working memory, with a step for each dimension."""

    def __init__(self, base, offset, shape, steps=None, scale=1.0):
        self.base, self.offset, self.shape = base, offset, list(shape)
        self.scale = scale  # still to be applied, by the product that it goes into
        if steps is None:
            steps = [int(np.prod(shape[i + 1:], dtype=np.int64)) for i in range(len(shape))]
        self.steps = list(steps)

    @property
    def size(self):
        return int(np.prod(self.shape, dtype=np.int64))

    def dense(self):
        assert self.scale == 1.0
        want = 1
        for n, step in zip(reversed(self.shape), reversed(self.steps)):
            if n != 1 and step != want:
                return False
            want *= n
        return True


class Memory:
    def __init__(self):
        self.taken, self.top = {}, 0

    def take(self, n):
        n = (n + 63) // 64 * 64
        at = 0
        for start, size in sorted(self.taken.items()):
            if start - at >= n:
                break
            at = max(at, start + size)
        self.taken[at] = n
        self.top = max(self.top, at + n)
        return at

    def free(self, at):
        del self.taken[at]


class Converter:
    def __init__(self, graph, side):
        import onnx

        self.attributes = lambda node: {a.name: onnx.helper.get_attribute_value(a) for a in node.attribute}
        self.constants = {i.name: onnx.numpy_helper.to_array(i) for i in graph.initializer}
        self.nodes = list(graph.node)
        for node in self.nodes:
            if node.op_type == "Constant":
                self.constants[node.output[0]] = onnx.numpy_helper.to_array(self.attributes(node)["value"])
        self.ops, self.weights, self.weight_top = [], [], 0
        self.memory, self.tensors, self.side = Memory(), {}, side
        self.results = []

    def weight(self, array):
        at = self.weight_top
        array = np.ascontiguousarray(array, np.float32).ravel()
        padded = np.zeros((array.size + 63) // 64 * 64, np.float32)
        padded[:array.size] = array
        self.weights.append(padded)
        self.weight_top += padded.size
        return at

    def new(self, shape):
        at = self.memory.take(int(np.prod(shape, dtype=np.int64)))
        return Tensor(at, at, shape)

    def op(self, *numbers):
        numbers = [int(n) for n in numbers]
        assert len(numbers) <= 16
        self.ops.append(numbers + [0] * (16 - len(numbers)))

    def copy(self, source, offset):
        """The numbers of a tensor one after the other, in as few pieces as possible."""
        run, axis = 1, len(source.shape)
        while axis and (source.shape[axis - 1] == 1 or source.steps[axis - 1] == run):
            axis -= 1
            run *= source.shape[axis]
        for k, index in enumerate(np.ndindex(*source.shape[:axis])):
            start = source.offset + sum(i * s for i, s in zip(index, source.steps))
            self.op(3, start, offset + k * run, run)

    def dense(self, tensor):
        if tensor.dense():
            return tensor
        result = self.new(tensor.shape)
        self.copy(tensor, result.offset)
        self.spare.append(result.base)
        return result

    def convert(self):
        ends = {}
        for node in self.nodes:
            match = HEAD.search(node.name)
            if node.op_type == "Conv" and match:
                ends[node.output[0]] = (int(match[1]) - 1, int(match[2]))
        named = {o: n for n in self.nodes for o in n.output}
        users = {}
        for node in self.nodes:
            for name in node.input:
                users.setdefault(name, []).append(node)
        one = any("one2one_cv2" in named[name].name for name in ends)
        ends = {n: e for n, e in ends.items() if ("one2one" in named[n].name) == one}
        masks = [n for n in self.nodes if n.op_type == "Conv" and n.name.endswith("/proto/cv3/conv/Conv")]

        # SiLU becomes a part of the convolution in front of it.
        self.silu, skipped = {}, set()
        for node in self.nodes:
            if node.op_type != "Conv":
                continue
            following = users.get(node.output[0], [])
            if sorted(n.op_type for n in following) == ["Mul", "Sigmoid"]:
                sigmoid, mul = sorted(following, key=lambda n: n.op_type, reverse=True)
                assert sigmoid.output[0] in mul.input
                self.silu[node.name] = mul.output[0]
                skipped |= {sigmoid.name, mul.name}
        for node in masks:
            ends[self.silu[node.name]] = (4, 0)

        # Only what leads to the results is needed.
        needed, rest = set(), [named[name] for name in ends]
        while rest:
            node = rest.pop()
            if node.name in needed or node.op_type == "Constant":
                continue
            needed.add(node.name)
            rest += [named[i] for i in node.input[:1 if node.op_type in ("Resize", "Reshape") else None] if i in named]
        todo = [n for n in self.nodes if n.name in needed and n.name not in skipped]
        output = lambda n: self.silu.get(n.name) or n.output[0]
        last = {}
        for k, node in enumerate(todo):
            for name in node.input:
                last[name] = k

        self.tensors["images"] = self.new([1, 3, self.side, self.side])
        bases = {"images": self.tensors["images"].base}
        for k, node in enumerate(todo):
            self.spare = []
            made = getattr(self, "on_" + node.op_type.lower())(node)
            for name, tensor in zip([output(node)] if node.op_type != "Split" else node.output, made):
                self.tensors[name] = tensor
                bases[name] = tensor.base
                if name in ends:
                    kind, level = ends[name]
                    _, c, h, w = tensor.shape
                    self.results.append((kind, level, tensor, c, h, w))
                    last[name] = len(todo)
            alive = {bases[name] for name in self.tensors if last.get(name, -1) > k}
            for base in set(self.memory.taken) - alive:
                self.memory.free(base)
        classes = mask = 0
        for kind, _, tensor, c, h, w in sorted(self.results, key=lambda r: (r[0], r[1])):
            self.op(9, kind, tensor.offset, c, h, w, self.side // h)
            classes = c if kind == 2 else classes
            mask = c if kind == 3 else mask
        self.ops.insert(0, [0, self.memory.top, self.weight_top, self.side, classes, mask] + [0] * 10)

    def on_conv(self, node):
        a = self.attributes(node)
        x = self.dense(self.tensors[node.input[0]])
        weight, bias = self.constants[node.input[1]], self.constants[node.input[2]]
        k, step, edge, groups = a["kernel_shape"][0], a["strides"][0], a["pads"][0], a["group"]
        assert k in (1, 3) and set(a["pads"]) == {edge} and set(a["dilations"]) == {1}
        _, _, h, w = x.shape
        y = self.new([1, weight.shape[0], (h + 2 * edge - k) // step + 1, (w + 2 * edge - k) // step + 1])
        self.op(1, k, x.offset, y.offset, self.weight(weight), self.weight(bias), weight.shape[1],
                weight.shape[0] // groups, h, w, y.shape[2], y.shape[3], step, edge, y.size,
                1 if node.name in self.silu else 0)
        return [y]

    def on_convtranspose(self, node):
        a = self.attributes(node)
        assert a["kernel_shape"] == [2, 2] and a["strides"] == [2, 2] and not any(a["pads"]) and a["group"] == 1
        x = self.dense(self.tensors[node.input[0]])
        weight, bias = self.constants[node.input[1]], self.constants[node.input[2]]
        _, cin, h, w = x.shape
        y = self.new([1, weight.shape[1], h * 2, w * 2])
        self.op(6, y.size, x.offset, y.offset, h, w, y.size,
                self.weight(weight.transpose(1, 2, 3, 0)), self.weight(bias), cin)
        return [y]

    def on_add(self, node):
        a, b = (self.dense(self.tensors[name]) for name in node.input)
        assert a.shape == b.shape
        y = self.new(a.shape)
        self.op(2, y.size, a.offset, y.offset, b.offset, y.size)
        return [y]

    def on_mul(self, node):
        scale = self.constants[node.input[1]]
        x = self.tensors[node.input[0]]
        assert scale.size == 1
        return [Tensor(x.base, x.offset, x.shape, x.steps, x.scale * float(scale))]

    def on_concat(self, node):
        parts = [self.tensors[name] for name in node.input]
        assert self.attributes(node)["axis"] == 1
        y = self.new([1, sum(p.shape[1] for p in parts)] + parts[0].shape[2:])
        at = y.offset
        for part in parts:
            self.copy(part, at)
            at += part.size
        return [y]

    def on_split(self, node):
        x, axis = self.tensors[node.input[0]], self.attributes(node)["axis"]
        sizes = self.constants[node.input[1]] if len(node.input) > 1 else [x.shape[axis] // len(node.output)] * len(node.output)
        parts, at = [], x.offset
        for n in map(int, sizes):
            shape = list(x.shape)
            shape[axis] = n
            parts.append(Tensor(x.base, at, shape, x.steps))
            at += n * x.steps[axis]
        return parts

    def on_reshape(self, node):
        x = self.dense(self.tensors[node.input[0]])
        shape = [int(n) for n in self.constants[node.input[1]]]
        shape = [x.shape[i] if n == 0 else n for i, n in enumerate(shape)]
        if -1 in shape:
            shape[shape.index(-1)] = x.size // -int(np.prod(shape))
        return [Tensor(x.base, x.offset, shape)]

    def on_transpose(self, node):
        x, order = self.tensors[node.input[0]], self.attributes(node)["perm"]
        return [Tensor(x.base, x.offset, [x.shape[i] for i in order], [x.steps[i] for i in order], x.scale)]

    def on_matmul(self, node):
        a, b = (self.tensors[name] for name in node.input)
        _, heads, rows, inner = a.shape
        cols = b.shape[3]
        y = self.new([1, heads, rows, cols])
        self.op(7, y.size, a.offset, y.offset, b.offset, rows, cols, inner, *a.steps[1:], *b.steps[1:],
                struct.unpack("<i", struct.pack("<f", a.scale * b.scale))[0], y.size)
        return [y]

    def on_softmax(self, node):
        x = self.tensors[node.input[0]]
        assert x.dense()
        rows = x.size // x.shape[-1]
        self.op(8, rows, x.offset, x.shape[-1], rows)
        return [x]

    def on_maxpool(self, node):
        a = self.attributes(node)
        assert a["kernel_shape"] == [5, 5] and a["strides"] == [1, 1] and a["pads"] == [2, 2, 2, 2]
        x = self.dense(self.tensors[node.input[0]])
        y = self.new(x.shape)
        self.op(4, y.size, x.offset, y.offset, x.shape[2], x.shape[3], y.size)
        return [y]

    def on_resize(self, node):
        a = self.attributes(node)
        assert a["mode"] == b"nearest"
        y = self.dense(self.tensors[node.input[0]])
        # The masks start at an eighth of the picture's size; everything else gets twice its size.
        target = self.side // 8 if "/proto/" in node.name else y.shape[2] * 2
        while y.shape[2] < target:
            x = y
            _, c, h, w = x.shape
            y = self.new([1, c, h * 2, w * 2])
            self.op(5, y.size, x.offset, y.offset, h, w, y.size)
        return [y]

    def write(self, path):
        ops, weights = np.array(self.ops, np.int32), np.concatenate(self.weights)
        header = {
            "__metadata__": {"format": "omega_nn_v1"},
            "ops": {"dtype": "I32", "shape": list(ops.shape), "data_offsets": [0, ops.nbytes]},
            "weights": {"dtype": "F32", "shape": [weights.size],
                        "data_offsets": [ops.nbytes, ops.nbytes + weights.nbytes]},
        }
        text = json.dumps(header, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 8)
        part = Path(path).with_suffix(".part")
        part.write_bytes(struct.pack("<Q", len(text)) + text + ops.tobytes() + weights.tobytes())
        part.replace(path)


def main():
    if len(sys.argv) not in (3, 4):
        sys.exit(__doc__)
    import onnx
    from ultralytics import YOLO

    side = int(sys.argv[3]) if len(sys.argv) == 4 else 960
    if side % 32 or not 320 <= side <= 1280:
        sys.exit("the side has to be a multiple of 32 from 320 to 1280")
    with tempfile.TemporaryDirectory() as folder:
        # The export is written beside the detector, so that works on a copy.
        copy = Path(shutil.copy(sys.argv[1], folder))
        YOLO(str(copy)).export(format="onnx", imgsz=side, opset=17, simplify=False, dynamic=False, device="cpu")
        graph = onnx.load(str(copy.with_suffix(".onnx"))).graph
    converter = Converter(graph, side)
    converter.convert()
    converter.write(sys.argv[2])
    print(f"{len(converter.ops)} steps, {converter.weight_top} weights, {converter.memory.top * 4 >> 20} MiB of working memory")


if __name__ == "__main__":
    main()
