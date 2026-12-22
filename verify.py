"""Decode an AI export and verify it contains distinct, nonblank frames."""
import sys
import imageio_ffmpeg as ff
import numpy as np
reader=ff.read_frames(sys.argv[1],pix_fmt="rgb24")
meta=next(reader)
w,h=meta["size"]
frames=np.stack([np.frombuffer(f,dtype=np.uint8).reshape(h,w,3) for f in reader])
print(w,h,meta['fps'],len(frames),'frames')
print('Mean absolute change',np.abs(np.diff(frames.astype(float),axis=0)).mean())
assert len(frames)==int(sys.argv[2])
assert all(frame.std()>1 for frame in frames)
assert len({frame.tobytes() for frame in frames})==len(frames)
