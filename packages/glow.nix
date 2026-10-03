{pkgs}:
pkgs.glow.overrideAttrs (old: {
  # Patch the writable vendor copy after buildGoModule configures it, keeping
  # the fetched dependency bundle and its vendorHash unchanged.
  postConfigure =
    (old.postConfigure or "")
    + ''
      chmod -R u+w vendor/charm.land/glamour/v2
      patch -d vendor/charm.land/glamour/v2 -p1 < ${./patches/glamour-table-borders.patch}
    '';
})
