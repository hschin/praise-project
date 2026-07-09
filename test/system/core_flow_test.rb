require "application_system_test_case"
require "open3"

# End-to-end coverage of the app's money path:
#   paste-import a song (Claude stubbed) → build a deck → export a PPTX (python stubbed).
# External boundaries (Claude API, python subprocess) are stubbed; everything else —
# controllers, jobs, Turbo Stream broadcasts, Stimulus controllers — runs for real.
class CoreFlowTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper

  FAKE_SECTIONS = [
    { "section_type" => "verse", "lines" => [
      { "chars" => %w[耶 稣 爱 我], "pinyin" => %w[yē sū ài wǒ] }
    ] },
    { "section_type" => "chorus", "lines" => [
      { "chars" => %w[主 爱 永 存], "pinyin" => %w[zhǔ ài yǒng cún] }
    ] }
  ].freeze

  SONG_TITLE = "耶稣爱我".freeze

  test "worship leader pastes a song, builds a deck, and exports a PPTX" do
    sign_in users(:one)

    # ── Step 1: paste-import a song ──────────────────────────────────────────
    visit new_song_path
    fill_in "title", with: SONG_TITLE
    fill_in "raw_lyrics", with: "耶稣爱我\n主爱永存"
    click_on "Import Pasted Lyrics"

    # Processing page must be subscribed to the import stream before the job
    # broadcasts, or the redirect update is lost.
    assert_text "Generating Simplified Chinese", wait: 5
    assert_selector "turbo-cable-stream-source[connected]", visible: false, wait: 5

    ClaudeLyricsService.stub(:import, { "unknown" => false, "sections" => FAKE_SECTIONS }) do
      perform_enqueued_jobs only: ImportSongJob
    end

    # The job broadcasts a redirect to the new song's page, which renders
    # each character above its pinyin.
    assert_text "VERSE", wait: 10
    assert_text "CHORUS"
    assert_text "yē"
    song = Song.find_by!(title: SONG_TITLE)
    assert song.done?
    assert_equal 2, song.lyrics.count
    assert_equal "yē sū ài wǒ", song.lyrics.order(:position).first.pinyin

    # ── Step 2: create a deck and add the song ───────────────────────────────
    visit decks_path
    click_on "New Deck"
    assert_current_path %r{/decks/\d+}, wait: 5
    deck = users(:one).decks.order(:created_at).last

    fill_in placeholder: "Search library...", with: SONG_TITLE
    within "[data-song-search-target='item']:not([hidden])", text: SONG_TITLE do
      find("button[type='submit']").click
    end

    assert_text "Song added to deck.", wait: 5
    assert_equal [ song.id ], deck.deck_songs.pluck(:song_id)

    # ── Step 3: export the deck ──────────────────────────────────────────────
    assert_selector "turbo-cable-stream-source[connected]", visible: false, wait: 5
    click_on "Export PPTX"
    assert_text "Generating…", wait: 5
    assert_equal 1, Export.generated.where(deck: deck).count

    # Stand in for the python script: write the .pptx the payload asks for.
    success_status = Object.new.tap { |o| o.define_singleton_method(:success?) { true } }
    Open3.stub(:capture3, ->(*_args, stdin_data: nil) {
      payload = JSON.parse(stdin_data)
      assert_equal deck.title, payload.dig("deck", "title")
      assert_equal SONG_TITLE, payload.dig("deck", "songs", 0, "title")
      File.write(payload["output_path"], "fake pptx bytes")
      [ "", "", success_status ]
    }) do
      perform_enqueued_jobs only: GeneratePptxJob
    end

    # The job broadcasts the ready state with a tokened download link.
    assert_link "Download PPTX", wait: 10
    href = find_link("Download PPTX")[:href]
    token = Rack::Utils.parse_query(URI.parse(href).query)["token"]
    output_path = Rails.cache.read("pptx_export_#{token}")
    assert output_path.present?, "expected download token in cache"
    assert File.exist?(output_path)
  ensure
    Dir.glob(File.join(Dir.tmpdir, "deck_*_*.pptx")).each { |f| File.delete(f) }
  end
end
