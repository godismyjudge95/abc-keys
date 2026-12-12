#!/usr/bin/env bash
# Redraws a 256 px picture in place as a white x-ray of itself on dark rounded film.
# fetch-pictures.sh runs it for the x-ray picture, so a toddler sees one bone and not a skeleton.
set -euo pipefail

png=$1
R=40 H=112
edge="(hypot(max(abs(X-128)-($H-$R),0),max(abs(Y-128)-($H-$R),0))-$R)"
glow="max(0,1-hypot(X-128,Y-128)/160)"

ffmpeg -v error -y -f lavfi -i "color=black:s=256x256,format=rgba" -i "$png" -filter_complex "
[0]geq=r='12+26*$glow':g='16+38*$glow':b='24+56*$glow':a='255*clip(0.5-$edge,0,1)'[film];
[1]format=rgba,hue=s=0,curves=all='0/0.55 1/1',colorchannelmixer=rr=0.90:gg=0.96:bb=1.0,scale=184:184:flags=lanczos,split[bone][halo];
[halo]colorchannelmixer=rr=0.6:gg=0.8:bb=1.0:aa=0.55,pad=256:256:36:36:color=black@0,gblur=sigma=8[halo];
[film][halo]overlay[film];[film][bone]overlay=36:36,format=rgba" -frames:v 1 "$png.tmp.png"
mv "$png.tmp.png" "$png"
