cask "prestream" do
  version "0.1.0"
  sha256 "1ee881f564c0b68ac39caf71aecaa157aaa5ca4d49e38fcd995824fafa85b106"

  url "https://github.com/AmineBarh/Prestream/releases/download/v#{version}/Prestream-#{version}.zip"
  name "Prestream"
  desc "Interview copilot that shows answers in a notch prompter, running locally"
  homepage "https://github.com/AmineBarh/Prestream"

  depends_on macos: ">= :sequoia"

  app "Prestream.app"

  # The app is signed with a personal certificate, not notarized by Apple.
  postflight do
    system_command "/usr/bin/xattr",
                   args: ["-dr", "com.apple.quarantine", "#{appdir}/Prestream.app"]
  end

  zap trash: [
    "~/Library/Application Support/Prestream",
    "~/Library/Preferences/dev.prestream.app.plist",
  ]
end
