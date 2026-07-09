class AdminController < ApplicationController
  before_action :authenticate_user!
  before_action :require_admin!

  def index
    @total_songs         = Song.where(import_status: "done").count
    @songs_attempted     = Song.where.not(import_status: "pending").count
    @import_success_rate = @songs_attempted > 0 ? (@total_songs.to_f / @songs_attempted * 100).round(1) : 0
    @total_decks         = Deck.count
    @total_users         = User.count
    @total_generated     = Export.generated.count
    @total_downloaded    = Export.downloaded.count

    @recent_songs = Song.where(import_status: "done").order(created_at: :desc).limit(8)
    @top_songs    = Song.joins(:deck_songs)
                        .group(Arel.sql("songs.id"), Arel.sql("songs.title"), Arel.sql("songs.artist"))
                        .order(Arel.sql("count(deck_songs.id) desc"))
                        .limit(8)
                        .pluck(Arel.sql("songs.title"), Arel.sql("songs.artist"), Arel.sql("count(deck_songs.id)"))

    @recent_decks = Deck.includes(:user, :exports).order(created_at: :desc).limit(10)
    @users        = User.includes(:decks).order(created_at: :desc)
    @weekly_activity = weekly_activity(weeks: 8)
  end

  def decks
    @decks = Deck.includes(:user, :exports, :deck_songs).order(created_at: :desc)
  end

  def deck
    @deck   = Deck.includes(:user, deck_songs: :song).find(params[:id])
    @exports = Export.where(deck: @deck).order(created_at: :desc)
  end

  private

  # Per-week counts for the last N weeks, most recent first.
  def weekly_activity(weeks:)
    week_starts = (0...weeks).map { |i| i.weeks.ago.to_date.beginning_of_week }
    since = week_starts.last.beginning_of_day

    decks     = count_by_week(Deck.where(created_at: since..))
    songs     = count_by_week(Song.where(import_status: "done", created_at: since..))
    generated = count_by_week(Export.generated.where(created_at: since..))
    downloads = count_by_week(Export.downloaded.where(created_at: since..))

    week_starts.map do |week|
      {
        week:      week,
        decks:     decks[week] || 0,
        songs:     songs[week] || 0,
        exports:   generated[week] || 0,
        downloads: downloads[week] || 0
      }
    end
  end

  def count_by_week(scope)
    scope.group(Arel.sql("date_trunc('week', created_at)")).count
         .transform_keys(&:to_date)
  end

  def require_admin!
    redirect_to root_path, alert: "Not authorized." unless current_user.admin?
  end
end
