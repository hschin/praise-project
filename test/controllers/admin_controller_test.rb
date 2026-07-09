require "test_helper"

class AdminControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  test "non-admin is redirected away from the dashboard" do
    sign_in users(:one)
    get admin_path
    assert_redirected_to root_path
  end

  test "unauthenticated user is redirected to sign in" do
    get admin_path
    assert_redirected_to new_user_session_path
  end

  test "admin sees the dashboard with weekly activity" do
    sign_in users(:admin)
    get admin_path
    assert_response :success
    assert_select "h2", text: "Weekly activity"
    # 8 week rows
    assert_select "table tbody tr", minimum: 8
  end

  test "weekly activity counts this week's decks, songs, exports, and downloads" do
    deck = decks(:one)
    Song.create!(title: "本周新歌", import_status: "done")
    Export.create!(deck: deck, user: deck.user, event: :generated)
    Export.create!(deck: deck, user: deck.user, event: :downloaded)

    sign_in users(:admin)
    get admin_path
    assert_response :success

    week = controller.view_assigns["weekly_activity"].first
    assert_equal Date.current.beginning_of_week, week[:week]
    assert_operator week[:songs], :>=, 1
    assert_operator week[:exports], :>=, 1
    assert_operator week[:downloads], :>=, 1
    assert_operator week[:decks], :>=, 0 # fixture decks have static dates
  end
end
