#!/bin/bash
# Source after setting work and linking MLX resources.
compile_experiment() {
  dir=.build/arm64-apple-macosx/release
  if [[ -f "$dir/gyeol.product/Objects.LinkFileList" ]]; then
    grep -v 'Gyeol.build/' "$dir/gyeol.product/Objects.LinkFileList" | sed "s/^'//;s/'$//" > "$work/objects"
    objects=(-Xlinker -filelist -Xlinker "$work/objects")
    modules="$dir/Modules"
    yy="$dir/yyjson.build/module.modulemap"
  else
    objects=(.build/release/*.o)
    modules=.build/release
    yy=.build/out/Intermediates.noindex/GeneratedModuleMaps/yyjson.modulemap
  fi
  swiftc -parse-as-library -O -target arm64-apple-macosx15.0 \
    -I "$modules" -I .build/checkouts/mlx-swift/Source/Cmlx/include \
    -I .build/checkouts/swift-numerics/Sources/_NumericsShims/include \
    -Xcc -fmodule-map-file="$yy" -module-cache-path "$work/cache" \
    -lc++ -framework Accelerate -framework Metal -lsqlite3 "${objects[@]}" \
    "$@"
}
