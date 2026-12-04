cask "snaprec" do
  version "1.0.0"
  sha256 "ff9c924f16ce81c6521b279cc317321a24830c859d366cf9301f583ee842be45"

  url "https://github.com/trnqlo85/SnapRec/releases/download/v#{version}/SnapRec-v#{version}-macOS.dmg"
  name "SnapRec"
  desc "Native macOS drag-to-record menu bar utility"
  homepage "https://github.com/trnqlo85/SnapRec"

  depends_on macos: ">= :sequoia"

  app "SnapRec.app"

  zap trash: [
    "~/Library/Logs/SnapRec.log",
    "~/Library/Preferences/com.local.SnapRec.plist",
  ]

  caveats <<~EOS
    SnapRec is ad-hoc signed. If macOS blocks first launch, run:
      xattr -cr /Applications/SnapRec.app
    or right-click SnapRec.app and choose Open.
    On first recording, grant Screen Recording permission in
    System Settings → Privacy & Security → Screen & System Audio Recording.
  EOS
end
