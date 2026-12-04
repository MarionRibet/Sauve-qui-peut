require "test_helper"

class ScenariosControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  test "index stores a valid game mode in session" do
    sign_in users(:one)
    get root_path(mode: "voice")
    assert_response :success
    assert_equal "voice", session[:game_mode]
  end

  test "index stores the voice_auto mode in session" do
    sign_in users(:one)
    get root_path(mode: "voice_auto")
    assert_response :success
    assert_equal "voice_auto", session[:game_mode]
    assert_select ".mode-switch-btn.active", text: /Vocal auto/
  end

  test "index ignores an invalid mode and defaults to cards" do
    sign_in users(:one)
    get root_path(mode: "hack")
    assert_response :success
    assert_nil session[:game_mode]
  end

  test "index marks the selected mode as active" do
    sign_in users(:one)
    get root_path(mode: "voice")
    assert_select ".mode-switch-btn.active", text: /Vocal/
  end
end
