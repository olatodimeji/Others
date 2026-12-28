let cart = JSON.parse(localStorage.getItem("cart") || "[]");
let allProducts = [];
let categories = [];
let currentCategory = "all";
let searchText = "";

// Makes text safe to show on the page
function esc(text) {
  return String(text ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

// "Kitchen & Dining" -> "kitchen-and-dining" (used in the web address)
function slugify(text) {
  return String(text)
    .toLowerCase()
    .replace(/&/g, "and")
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "");
}

async function loadProducts() {
  const [productsRes, categoriesRes] = await Promise.all([
    fetch("products.json"),
    fetch("categories.json")
  ]);

  const productData = await productsRes.json();
  allProducts = productData.products.map((p, i) => ({
    ...p,
    id: i + 1,
    category: p.category || ""
  }));

  // Categories come from categories.json (managed in the CMS), in the order you set there
  try {
    if (categoriesRes.ok) {
      const categoryData = await categoriesRes.json();
      categories = [...new Set((categoryData.categories || []).map(c => c.name).filter(Boolean))];
    }
  } catch (err) {
    categories = [];
  }

  // Safety net: if categories.json is missing or empty, use the categories found on products
  if (categories.length === 0) {
    categories = [...new Set(allProducts.map(p => p.category).filter(Boolean))];
  }

  buildNav();
  readHash();
  render();
  updateCount();

  window.addEventListener("hashchange", () => {
    readHash();
    render();
  });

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
    categories.map(c => `<button data-cat="${esc(slugify(c))}">${esc(c)}</button>`).join("");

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
  const known = categories.map(slugify);
  currentCategory = known.includes(slug) ? slug : "all";
}

function render() {
  const grid = document.getElementById("product-grid");
  const title = document.getElementById("section-title");

  // Highlight the active category button
  document.querySelectorAll("#category-nav button").forEach(btn => {
    btn.classList.toggle("active", btn.dataset.cat === currentCategory);
  });

  // Filter by category and search text
  let list = allProducts;
  if (currentCategory !== "all") {
    list = list.filter(p => slugify(p.category) === currentCategory);
  }
  if (searchText) {
    list = list.filter(p =>
      (p.name + " " + (p.description || "") + " " + p.category)
        .toLowerCase()
        .includes(searchText)
    );
  }

  // Heading
  if (title) {
    const match = categories.find(c => slugify(c) === currentCategory);
    title.textContent = searchText ? "Search results" : (match || "All products");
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
      <p class="price">£${Number(p.price).toFixed(2)}</p>
      <button ${p.soldOut ? "disabled" : ""} onclick="addToCart(${p.id})">
        ${p.soldOut ? "Sold out" : "Add to cart"}
      </button>
    </div>
  `).join("");
}

function addToCart(id) {
  cart.push(id);
  localStorage.setItem("cart", JSON.stringify(cart));
  updateCount();
}

function updateCount() {
  document.getElementById("cart-count").textContent = cart.length;
}

loadProducts();
