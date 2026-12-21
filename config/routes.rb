Rails.application.routes.draw do
  mount Handbook::Engine => "/help"

  resources :readings do
    resource :review_like, only: [:create, :destroy]
    resources :review_comments, only: [:create, :destroy]
    collection do
      # always CSV, so a signed-out visit to /readings/export isn't stored as an HTML return page
      get :export, defaults: {format: :csv}
    end
    post :reread, on: :member
  end
  resource :goodreads_import, only: [:new, :create]
  resources :books
  resources :series
  resources :reading_challenges, only: [:index, :new, :create, :edit, :update]
  resources :api_tokens, only: [:index, :new, :create, :destroy]
  resources :shelves do
    resources :shelf_books, only: [:create, :destroy], path: "books"
  end
  get "book_search", to: "book_search#index"
  get "feed", to: "activities#index"
  resource :stats, only: [:show]
  resources :notifications, only: [:index, :update] do
    collection do
      patch :mark_all_read
    end
  end
  resources :buddy_reads, only: [:index, :new, :create, :show, :update] do
    resources :messages, only: [:create], controller: "buddy_read_messages"
  end
  resources :clubs do
    resource :membership, only: [:create, :destroy], controller: "club_memberships"
    resources :posts, only: [:create, :destroy], controller: "club_posts"
  end
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  get "up" => "rails/health#show", :as => :rails_health_check

  root "readings#index"

  resources :passwords, controller: "clearance/passwords", only: [:new, :create, :edit, :update]
  resource :session, controller: "sessions", only: [:new, :create, :destroy]
  resources :users, controller: "clearance/users", only: [:new, :create]
  resources :users, controller: "profiles", only: [:show] do
    member do
      get :followers
      get :following
    end
    resource :follow, only: [:create, :destroy]
  end

  resource :account, only: [:edit, :update, :destroy]
  resource :email_confirmation, only: [:create]
  get "confirm_email/:token", to: "email_confirmations#confirm", as: :confirm_email

  namespace :admin do
    root "dashboard#index"
    resources :users, only: [:index, :edit, :update]
    resources :readings, only: [:index, :destroy]
    resources :audit_logs, only: [:index]
  end

  namespace :api do
    namespace :v1 do
      resource :session, only: [:show, :create, :destroy]
      resource :book_search, only: [:show]
      resources :books, only: [:index, :show, :create, :update, :destroy]
      resources :readings, only: [:index, :show, :create, :update, :destroy] do
        post :bulk, on: :collection
        resource :review_like, only: [:create, :destroy]
        resources :review_comments, only: [:create, :destroy]
      end
      resources :shelves, only: [:index, :show, :create, :update, :destroy] do
        resources :shelf_books, only: [:create, :destroy], path: "books"
      end
      resources :users, only: [] do
        resource :follow, only: [:create, :destroy]
      end
      resources :reading_challenges, only: [:index, :create, :update]
      resource :stats, only: [:show]
      resources :clubs, only: [:index, :show, :create, :update, :destroy] do
        resource :membership, only: [:create, :destroy], controller: "club_memberships"
        resources :posts, only: [:create, :destroy], controller: "club_posts"
      end
      resources :buddy_reads, only: [:index, :create, :show, :update] do
        resources :messages, only: [:create], controller: "buddy_read_messages"
      end
      resources :notifications, only: [:index, :update] do
        collection do
          patch :mark_all_read
        end
      end
      resources :tags, only: [:index]
      resources :favorite_genres, only: [:index, :create, :destroy]

      namespace :admin do
        resource :dashboard, only: [:show]
        resources :users, only: [:index, :update]
        resources :readings, only: [:index]
      end
    end

    get "docs", to: "docs#index"
    get "docs/openapi.yaml", to: "docs#openapi", as: :openapi
  end
end
