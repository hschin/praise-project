require "application_system_test_case"

class SongsSystemTest < ApplicationSystemTestCase
  # ── Song library ─────────────────────────────────────────────────────────────

  test "song index shows done songs and search input" do
    Song.create!(title: "宇宙之光", artist: "讚美之泉", import_status: "done")
    sign_in_and_visit songs_path

    assert_text "宇宙之光", wait: 5
    assert_selector "input[placeholder*='Search']"
  end

  test "song index search filters client-side" do
    Song.create!(title: "宇宙之光", artist: "讚美之泉", import_status: "done")
    Song.create!(title: "Amazing Grace", artist: "Traditional", import_status: "done")
    sign_in_and_visit songs_path

    fill_in placeholder: "Search by title, English name, or artist...", with: "Amazing"
    assert_selector "[data-song-search-target='item']:not([hidden])", text: /Amazing Grace/, wait: 5
    assert_no_selector "[data-song-search-target='item']:not([hidden])", text: /宇宙之光/, wait: 5
  end

  test "empty library still offers import and paste entry points" do
    Song.destroy_all
    sign_in_and_visit songs_path

    assert_text "Import from web", wait: 5
    assert_text "Paste lyrics"
    # Rendered uppercase via CSS text-transform
    assert_text(/don't see the song you want\?/i)
  end

  # ── Import flow ───────────────────────────────────────────────────────────────

  test "paste lyrics card navigates to the paste form" do
    sign_in_and_visit songs_path

    click_on "Paste lyrics"
    assert_current_path new_song_path, ignore_query: true
    assert_text "Add Song", wait: 5
    assert_selector "textarea#raw_lyrics"
  end

  test "processing page renders the import status indicator" do
    sign_in_and_visit processing_songs_path(title: "讚美之泉")

    # Rendered uppercase via CSS text-transform
    assert_text(/importing song/i, wait: 5)
    assert_text "讚美之泉"
    assert_text "Generating Simplified Chinese + pinyin"
  end

  # ── Song show ─────────────────────────────────────────────────────────────────

  test "done song show page has add to deck link" do
    song = Song.create!(title: "Grace Alone", artist: "Sovereign Grace", import_status: "done")
    sign_in_and_visit song_path(song)

    assert_link "Add to deck", wait: 5
  end

  test "failed song show page renders error copy with title" do
    song = Song.create!(title: "UnknownSong", import_status: "failed")
    sign_in_and_visit song_path(song)

    assert_text "Couldn't find lyrics for", wait: 5
    assert_text "UnknownSong", wait: 5
  end
end
