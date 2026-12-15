require "rails_helper"

RSpec.describe "Post Reports", type: :request do
  let(:author) { create(:user) }
  let(:reporter) { create(:user) }
  let(:post_record) { create(:post, user: author, title: "Suspicious Listing") }

  describe "POST /posts/:id/report" do
    it "requires authentication" do
      post report_post_path(post_record)
      expect(response).to redirect_to(new_user_session_path)
    end

    it "prevents reporting your own post" do
      sign_in author
      create(:user, email: PostsController::MODERATOR_EMAILS.first)

      expect {
        post report_post_path(post_record)
      }.not_to change(Message, :count)

      expect(response).to redirect_to(post_path(post_record))
      expect(flash[:alert]).to eq("You cannot report your own post.")
    end

    it "sends a direct message to a team moderator" do
      sign_in reporter
      moderator = create(:user, email: PostsController::MODERATOR_EMAILS.first)

      expect {
        post report_post_path(post_record)
      }.to change(Message, :count).by(1)

      expect(response).to redirect_to(post_path(post_record))
      expect(flash[:notice]).to eq("Post reported to the LionDen team.")

      conversation = Conversation.direct_between(reporter, moderator)
      message = conversation.messages.last
      expect(message.body).to include("[Post Report] Post ##{post_record.id} (Suspicious Listing)")
      expect(message.body).to include(post_path(post_record))
    end

    it "prevents duplicate reports from the same user and hides the Report button" do
      sign_in reporter
      create(:user, email: PostsController::MODERATOR_EMAILS.first)

      post report_post_path(post_record)

      expect {
        post report_post_path(post_record)
      }.not_to change(Message, :count)

      expect(response).to redirect_to(post_path(post_record))
      expect(flash[:alert]).to eq("You have already reported this post.")

      get post_path(post_record)
      expect(response.body).to include("Reported")
      expect(response.parsed_body.css("form[action='#{report_post_path(post_record)}']")).to be_empty
    end

    it "redirects cleanly even when no team moderator account exists" do
      sign_in reporter

      expect {
        post report_post_path(post_record)
      }.not_to change(Message, :count)

      expect(response).to redirect_to(post_path(post_record))
      expect(flash[:notice]).to eq("Post reported to the LionDen team.")
    end
  end
end
