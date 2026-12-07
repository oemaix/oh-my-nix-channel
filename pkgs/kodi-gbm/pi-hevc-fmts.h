/* Inserted after <linux/videodev2.h> in the request FFmpeg.
   The LibreELEC v4l2-request series maps the Pi HEVC column formats only
   when the kernel headers define them. nixpkgs linux-headers 7.1 does not.
   These are the Raspberry Pi uapi fourccs (lowercase "c"). A later header
   that defines the macros wins. */
#ifndef V4L2_PIX_FMT_NV12MT_COL128
#define V4L2_PIX_FMT_NV12MT_COL128 v4l2_fourcc('N', 'c', '1', '2')
#endif
#ifndef V4L2_PIX_FMT_NV12MT_10_COL128
#define V4L2_PIX_FMT_NV12MT_10_COL128 v4l2_fourcc('N', 'c', '3', '0')
#endif
