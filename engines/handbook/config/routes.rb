Handbook::Engine.routes.draw do
  # Reading help: public, filtered by the visitor's roles. HTML and JSON alike.
  root "home#index"
  resources :pages, only: [:show] do
    get :panel, on: :member
    resources :votes, only: [:create]
  end
  get "context", to: "contexts#lookup", as: :context_lookup
  get "search", to: "searches#show", as: :search

  # Editing help: editors only (H2)
  resources :sections, except: [:show] do
    patch :move, on: :member
    resources :pages, only: [:new, :create]
  end
  resources :pages, only: [:edit, :update, :destroy] do
    patch :move, on: :member
    resources :entries, only: [:new, :create]
    resources :contexts, only: [:create]
  end
  resources :contexts, only: [:destroy]
  resources :entries, only: [:show, :edit, :update, :destroy] do
    patch :move, on: :member
  end
end
