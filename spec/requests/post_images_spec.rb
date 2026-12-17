require "rails_helper"

RSpec.describe "Post Images", type: :request do
  let(:user) { create(:user) }

  before { sign_in user }

  def uploaded_png(content: "fake-png-bytes", content_type: "image/png", filename: "photo.png")
    tempfile = Tempfile.new([ "test", File.extname(filename) ])
    tempfile.binmode
    tempfile.write(content)
    tempfile.rewind
    Rack::Test::UploadedFile.new(tempfile.path, content_type, true, original_filename: filename)
  end

  describe "POST /posts with image" do
    it "saves a valid image and serves it via GET /posts/:id/image" do
      file = uploaded_png

      expect {
        post posts_path, params: {
          post: {
            title: "Desk for sale",
            category: "Buy/Sell",
            expiration_preset: "Tonight",
            image: file
          }
        }
      }.to change(Post, :count).by(1)

      created = Post.last
      expect(created).to be_image

      get posts_path
      expect(response.body).to include(image_post_path(created))

      get post_path(created)
      expect(response.body).to include(image_post_path(created))

      get image_post_path(created)
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("image/png")
      expect(response.body).to eq("fake-png-bytes")
    end

    it "rejects unsupported file types" do
      file = uploaded_png(content: "plain text", content_type: "text/plain", filename: "notes.txt")

      expect {
        post posts_path, params: {
          post: {
            title: "Bad file",
            category: "Social",
            expiration_preset: "Tonight",
            image: file
          }
        }
      }.not_to change(Post, :count)

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "rejects images larger than 2 MB" do
      oversized = uploaded_png(content: "a" * (Post::MAX_IMAGE_SIZE + 1))

      expect {
        post posts_path, params: {
          post: {
            title: "Too big",
            category: "Social",
            expiration_preset: "Tonight",
            image: oversized
          }
        }
      }.not_to change(Post, :count)

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "PATCH /posts/:id removing image" do
    it "removes the existing image and returns 404 from /image" do
      post_record = create(:post, user: user, image_data: "png-data", image_content_type: "image/png")

      patch post_path(post_record), params: { post: { remove_image: "1" } }
      expect(post_record.reload).not_to be_image

      get image_post_path(post_record)
      expect(response).to have_http_status(:not_found)
    end
  end
end
