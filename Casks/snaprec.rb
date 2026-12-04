cask "snaprec" do
  version "1.0.0"
  sha256 "c32786188d76f64aa3260d201e6a59b1a1180d4e41635c88ae8803770c09fbb7"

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
