cask "opentile" do
  version "1.0.0"
  sha256 "3bf2fe8a7be6b46a4b6ed5ad6db7a0bcbc5c5bfb3c2fd9d819cc8e7c81f00428"

  url "https://github.com/danieldominguez8/OpenTile/releases/download/v#{version}/OpenTile-#{version}.dmg"
  name "OpenTile"
  desc "Arrange Mac windows with keyboard shortcuts and custom layouts"
  homepage "https://danieldominguez8.github.io/OpenTile/"

  auto_updates true
  depends_on macos: ">= :ventura"

  app "OpenTile.app"
end
