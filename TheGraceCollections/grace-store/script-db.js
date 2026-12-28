// ---------- Supabase connection (public values, safe to keep here) ----------
const SUPABASE_URL = "https://olrllamxxfcgmqdycdau.supabase.co";
const SUPABASE_KEY = "sb_publishable_Q1TuoAXYOJq0To_b5qLyvA_Ja3v_PS3";

// Fetch rows from the database through Supabase's REST address
async function db(path) {
  const res = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    headers: { apikey: SUPABASE_KEY }
  });
  if (!res.ok) throw new Error(`Database request failed (${res.status})`);
  return res.json();
}

// ---------- State ----------
// New storage name, so the old test cart (10 items) no longer shows
let cart = JSON.parse(localStorage.getItem("cart_v2") || "[]");
let allProducts = [];
let categories = [];          // [{ name, slug }] in the order set in the database
let currentCategory = "all";  // a category slug, or "all"
let searchText = "";

// Makes text safe to show on the page
function esc(text) {
  return String(text ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

async function loadShop() {
  const grid = document.getElementById("product-grid");
  try {
    const [cats, prods] = await Promise.all([
      db("categories?select=name,slug,position&order=position.asc"),
      db("products?select=id,name,description,price_pence,image_url,stock,categories(name,slug)&active=eq.true&order=created_at.asc")
    ]);

    categories = cats;
    allProducts = prods.map(p => ({
      id: p.id,
      name: p.name,
      description: p.description,
      price: p.price_pence / 100,
      image: p.image_url,
      soldOut: p.stock <= 0,
      categorySlug: p.categories ? p.categories.slug : "",
      categoryName: p.categories ? p.categories.name : ""
    }));
  } catch (err) {
    console.error(err);
    grid.innerHTML = "<p>Sorry, we couldn't load the products right now. Please try again shortly.</p>";
    return;
  }

  buildNav();
  readHash();
  render();
  updateCount();

  window.addEventListener("hashchange", () => { readHash(); render(); });

  const searchBox = document.getElementById("search");
  if (searchBox) {
    searchBox.addEventListener("input", () => {
      searchText = searchBox.value.trim().toLowerCase();
      render();
    });
  }
}

function buildNav() {
  const nav = document.getElementById("category-nav");
  if (!nav) return;
  nav.innerHTML =
    `<button data-cat="all">All products</button>` +
    categories.map(c => `<button data-cat="${esc(c.slug)}">${esc(c.name)}</button>`).join("");

  nav.addEventListener("click", e => {
    const btn = e.target.closest("button[data-cat]");
    if (!btn) return;
    const slug = btn.dataset.cat;
    if (slug === "all") {
      history.pushState("", document.title, window.location.pathname);
      currentCategory = "all";
      render();
    } else {
      location.hash = slug;
    }
  });
}

// Work out which category is selected from the web address (e.g. #beverages)
function readHash() {
  const slug = location.hash.slice(1);
  currentCategory = categories.some(c => c.slug === slug) ? slug : "all";
}

function render() {
  const grid = document.getElementById("product-grid");
  const title = document.getElementById("section-title");

  document.querySelectorAll("#category-nav button").forEach(btn => {
    btn.classList.toggle("active", btn.dataset.cat === currentCategory);
  });

  let list = allProducts;
  if (currentCategory !== "all") {
    list = list.filter(p => p.categorySlug === currentCategory);
  }
  if (searchText) {
    list = list.filter(p =>
      (p.name + " " + (p.description || "") + " " + p.categoryName)
        .toLowerCase()
        .includes(searchText)
    );
  }

  if (title) {
    const match = categories.find(c => c.slug === currentCategory);
    title.textContent = searchText ? "Search results" : (match ? match.name : "All products");
  }

  if (list.length === 0) {
    grid.innerHTML = `<p>No products found.</p>`;
    return;
  }

  grid.innerHTML = list.map(p => `
    <div class="card">
      ${p.soldOut ? '<span class="badge">Sold out</span>' : ''}
      <img src="${esc(p.image)}" alt="${esc(p.name)}">
      <h3>${esc(p.name)}</h3>
      ${p.description ? `<p class="desc">${esc(p.description)}</p>` : ""}
      <p class="price">£${p.price.toFixed(2)}</p>
      <button ${p.soldOut ? "disabled" : ""} onclick="addToCart('${esc(p.id)}')">
        ${p.soldOut ? "Sold out" : "Add to cart"}
      </button>
    </div>
  `).join("");
}

function addToCart(id) {
  cart.push(id);
  localStorage.setItem("cart_v2", JSON.stringify(cart));
  updateCount();
}

function updateCount() {
  document.getElementById("cart-count").textContent = cart.length;
}

loadShop();
