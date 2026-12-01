#!/usr/bin/env bash
# Downloads one sample per camera vendor from raw.pixls.us (all files there are CC0).
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p samples
base=https://raw.pixls.us/data
for path in \
  "Canon/EOS 5D Mark IV/B13A0729.CR2" \
  "Canon/EOS R5/Canon_EOS_R5_CRAW_ISO_100_nocrop_nodual.CR3" \
  "Nikon/D850/Nikon-D850-12bit-lossless-compressed.NEF" \
  "Sony/ILCE-7M3/_DSC0009.ARW" \
  "Fujifilm/X-T3/AFXT2720.RAF" \
  "Panasonic/DC-G9/P1000475.RW2" \
  "Olympus/E-M1MarkII/Olympus_EM1mk2_Standard_20MP.ORF" \
  "Pentax/K-1/IMGP8550.PEF" \
  "Leica/M10/f5381888.dng" \
  "Samsung/NX1/2016-07-23-142101_sam_9364.srw" \
  "Apple/iPhone 12 Pro/IMG_1361.DNG"; do
  vendor=${path%%/*}
  out="samples/${vendor}_${path##*/}"
  [[ -s $out ]] || curl -fsSL "$base/${path// /%20}" -o "$out"
  echo "$out"
done
