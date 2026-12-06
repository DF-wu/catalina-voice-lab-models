"""Fixture service runtime for tests/smoke.sh: checks the started container instead of serving."""

import json
import os
from pathlib import Path

assert os.getuid() == 1000 and os.getgid() == 1000, "Expected uid and gid 1000"
assert "CATALINA_MODEL_KEY" not in os.environ, "The age identity leaked into the service"
assert not Path("/tmp/catalina/identity").exists(), "The age identity file was left behind"

# The voices archive replaces the base bundle's assets, except for a mounted development bundle.
voice = json.loads(Path("/assets/kanna/voice.json").read_text())
assert voice["gpt_weights"] == os.environ.get("CHECK_ASSETS", "voices.ckpt"), voice
assert Path("/deps").is_dir() and Path("/upstream/nltk_data").is_dir() and Path("/graphs").is_dir()
assert Path("/lab/runtime/check.py").is_file()
Path("/work/cache").mkdir(parents=True)

backend = os.environ["CATALINA_BACKEND"]
import torch

assert torch.tensor([2, 3]).sum().item() == 5
if backend == "cuda":
    assert torch.version.cuda, "Expected a CUDA build of PyTorch"
    assert torch.backends.cudnn.version(), "Expected a usable cuDNN library"
    if Path("/opt/catalina/cuda126").is_dir():
        import torchaudio

        assert "sm_60" in torch._C._cuda_getArchFlags(), "Expected Pascal kernels"
        assert torchaudio.__file__.startswith("/opt/catalina/cuda126/"), torchaudio.__file__
        assert os.environ["CATALINA_PRECISION"] == "fp16"
elif backend == "rx570":
    import onnxruntime

    assert Path(os.environ["VK_DRIVER_FILES"]).is_file(), "Expected the RADV Vulkan driver"
    print(f"check: onnxruntime {onnxruntime.__version__}")
else:
    raise AssertionError(f"Unknown backend {backend}")
print(f"check: {backend}, PyTorch {torch.__version__}, CUDA {torch.version.cuda}")
print("check: ok")
