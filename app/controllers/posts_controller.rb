class PostsController < ApplicationController
  REPLIES_PREVIEW_COUNT = 5
  MODERATOR_EMAILS = %w[
    ay2667@columbia.edu
    rc3934@columbia.edu
    jsw2219@columbia.edu
    sm5586@barnard.edu
  ].freeze

  before_action :set_active_post, only: [ :show, :report, :image ]
  before_action :set_post, only: [ :edit, :update, :destroy ]
  before_action :authorize_author!, only: [ :edit, :update, :destroy ]

  def index
    @posts = Post.active.preload(:user, :replies, :likes)
    @filter_params = {}
    @search_query = params[:q].to_s.strip

    if params[:feed] == "following"
      followed = current_user.followed_categories
      @posts = @posts.where(category: followed)
      @view_title = "Following"
      @follows_nothing = followed.empty?
      @filter_params = { feed: "following" }
    elsif params[:feed] == "mine"
      @posts = @posts.where(user: current_user)
      @view_title = "My Posts"
      @filter_params = { feed: "mine" }
    elsif Post::CATEGORIES.include?(params[:category])
      @posts = @posts.where(category: params[:category])
      @view_title = params[:category]
      @filter_params = { category: params[:category] }
    else
      @view_title = @search_query.present? ? "Search results" : "All posts"
    end

    if @search_query.present?
      @posts = @posts.search(@search_query)
      @filter_params[:q] = @search_query
    end

    @sort = params[:sort] == "trending" ? "trending" : "newest"
    @posts = @sort == "trending" ? @posts.trending : @posts.newest_first
  end

  def show
    @already_reported = @post.user != current_user && already_reported?(@post)
    all_replies = @post.replies.includes(:user).order(created_at: :desc, id: :desc).to_a
    @replies_total = all_replies.size
    @showing_all_replies = params[:replies] == "all" || @replies_total <= REPLIES_PREVIEW_COUNT
    @replies = @showing_all_replies ? all_replies : all_replies.first(REPLIES_PREVIEW_COUNT)
    @hidden_replies_count = @replies_total - @replies.size
    @first_hidden_reply = all_replies[REPLIES_PREVIEW_COUNT] unless @showing_all_replies
  end

  def new
    @post = current_user.posts.build()
  end

  def create
    @post = current_user.posts.build(post_params)
    if @post.save
      redirect_to @post, notice: "Post was successfully created."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @post.expiration_preset ||= "Custom"
    @post.custom_expires_at ||= @post.expires_at&.change(sec: 0)
  end

  def update
    if @post.update(post_params)
      redirect_to @post, notice: "Post was successfully updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @post.destroy
    redirect_to posts_path, notice: "Post was successfully deleted."
  end

  def report
    if @post.user == current_user
      redirect_to @post, alert: "You cannot report your own post."
      return
    end

    if already_reported?(@post)
      redirect_to @post, alert: "You have already reported this post."
      return
    end

    moderator = User.where(email: MODERATOR_EMAILS).where.not(id: current_user.id).first
    if moderator.present?
      conversation = Conversation.direct_between(current_user, moderator)
      conversation.messages.create!(
        user: current_user,
        kind: "text",
        body: "[Post Report] Post ##{@post.id} (#{@post.title}) - #{post_url(@post)}"
      )
    end

    redirect_to @post, notice: "Post reported to the LionDen team."
  end

  def image
    if @post.image?
      send_data @post.image_data, type: @post.image_content_type, disposition: "inline"
    else
      head :not_found
    end
  end

  private

  def set_active_post
    @post = Post.active.find_by(id: params[:id])
    return if @post.present?

    if action_name == "image"
      head :not_found
    elsif Post.exists?(id: params[:id])
      redirect_to posts_path, alert: "This post has expired."
    else
      raise ActiveRecord::RecordNotFound
    end
  end

  def set_post
    @post = Post.find(params[:id])
  end

  def authorize_author!
    unless @post.user == current_user
      redirect_to posts_path, alert: "You are not authorized to edit this post."
    end
  end

  def already_reported?(post)
    Message.where(user: current_user)
           .where("body LIKE ?", "[Post Report] Post ##{post.id} (%")
           .exists?
  end

  def post_params
    params.require(:post).permit(
      :title,
      :body,
      :category,
      :anonymous,
      :expiration_preset,
      :custom_expires_at,
      :expires_at,
      :event_date,
      :event_time,
      :event_start_time,
      :event_end_time,
      :location,
      :date,
      :time,
      :spots_available,
      :image,
      :remove_image
    )
  end
end
