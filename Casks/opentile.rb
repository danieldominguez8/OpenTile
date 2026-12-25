cask "opentile" do
  version "1.7.0"
  sha256 "f1ddc535428ad348eaf69e3d7ac8bbf794ee34b817f8f09027bcfe5129a5549d"

  url "https://github.com/danieldominguez8/OpenTile/releases/download/v#{version}/OpenTile-#{version}.dmg"
  name "OpenTile"
  desc "Arrange Mac windows with keyboard shortcuts and custom layouts"
  homepage "https://danieldominguez8.github.io/OpenTile/"

  auto_updates true
  depends_on macos: :ventura

  app "OpenTile.app"
end
