require "application_system_test_case"

class DecksSystemTest < ApplicationSystemTestCase
  # ── Deck index ───────────────────────────────────────────────────────────────

  test "deck index shows existing decks" do
    sign_in_and_visit decks_path
    assert_selector "h1, [class*='headline']", text: /Sunday|My|deck/i, wait: 5
    assert_current_path decks_path
  end

  test "unauthenticated user is redirected to sign in" do
    visit decks_path
    assert_current_path new_user_session_path
  end

  test "quick create navigates to the new deck editor" do
    sign_in_and_visit decks_path

    click_on "New Deck"
    # Quick-create posts and redirects to the deck show page
    assert_current_path %r{/decks/\d+}, wait: 5
  end

  # ── Deck editor ──────────────────────────────────────────────────────────────

  test "deck show renders arrangement panel and song library panel" do
    sign_in_and_visit deck_path(decks(:one))

    assert_text "Arrangement", wait: 5
    assert_text "Add Songs"
  end

  test "song search filters library items" do
    Song.create!(title: "Amazing Grace", artist: "John Newton", import_status: "done")
    sign_in_and_visit deck_path(decks(:one))

    fill_in placeholder: "Search library...", with: "Amazing"
    assert_selector "[data-song-search-target='item']:not([hidden])", text: /Amazing Grace/, wait: 5

    # Items not matching should be hidden
    fill_in placeholder: "Search library...", with: "ZZZNOMATCH"
    assert_no_selector "[data-song-search-target='item']:not([hidden])", wait: 5
  end

  test "inline-edit saves a new deck title" do
    sign_in_and_visit deck_path(decks(:one))

    # The pencil button is only opacity-0 (still takes up space, not display:none),
    # so it's clickable without hovering — hover-then-click was flaky in CI headless
    # Chrome because the opacity transition shifts coordinates mid-click.
    find("button[aria-label='Edit title']", visible: :all).click
    input = find("input[data-inline-edit-target='input']")
    input.set("Renamed Deck Title")
    input.send_keys :enter

    assert_text "Renamed Deck Title", wait: 5

    # Persist check: reload and verify
    visit deck_path(decks(:one))
    assert_text "Renamed Deck Title", wait: 5
  end

  # ── Export button states ─────────────────────────────────────────────────────

  test "export button renders in idle state on fresh deck show" do
    sign_in_and_visit deck_path(decks(:one))

    assert_selector "#export_button_#{decks(:one).id}", wait: 5
    # Idle state shows the download icon
    within "#export_button_#{decks(:one).id}" do
      assert_selector ".material-symbols-outlined", text: /download/
    end
  end

  test "clicking export transitions button to generating state" do
    sign_in_and_visit deck_path(decks(:one))

    find("#export_button_#{decks(:one).id}").click_on("Export PPTX")

    # The Turbo Stream response swaps in the disabled generating button
    assert_selector "#export_button_#{decks(:one).id} button[disabled]", text: /Generating/, wait: 5
  end

  # ── Auto-save indicator ───────────────────────────────────────────────────────

  test "auto-save indicator element is present in deck editor" do
    sign_in_and_visit deck_path(decks(:one))

    # The indicator exists but stays hidden until a save fires
    assert_selector "[data-auto-save-target='indicator']", visible: :all, wait: 5
  end
end
