"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const { initialTickets, summarize, filterTickets, createTicket, toggleStatus } = require("../site/tickets.js");

test("starts with the six baseline tickets and expected summary", () => {
    assert.deepEqual(summarize(initialTickets()), { total: 6, open: 4, resolved: 2, openHigh: 2 });
});

test("filters by category and searches title, location, and ID", () => {
    const tickets = initialTickets();
    assert.deepEqual(filterTickets(tickets, "Network", "Wi-Fi").map(ticket => ticket.id), ["L103"]);
    assert.deepEqual(filterTickets(tickets, "", "L106").map(ticket => ticket.id), ["L106"]);
});

test("creates a trimmed ticket with the next sequential ID", () => {
    const created = createTicket(initialTickets(), { title: " Mouse broken ", location: " Lab B ", category: "Computers", priority: "High" });
    assert.equal(created.at(-1).id, "L107");
    assert.equal(created.at(-1).title, "Mouse broken");
    assert.equal(created.at(-1).status, "Open");
});

test("rejects blank and invalid ticket details", () => {
    assert.throws(() => createTicket(initialTickets(), { title: " ", location: "Lab B", category: "Computers", priority: "High" }), /valid fault details/);
    assert.throws(() => createTicket(initialTickets(), { title: "Fault", location: "Lab B", category: "Other", priority: "High" }), /valid fault details/);
});

test("toggles tickets between open and resolved without mutating input", () => {
    const original = initialTickets();
    const resolved = toggleStatus(original, "L101");
    assert.equal(resolved[0].status, "Resolved");
    assert.equal(original[0].status, "Open");
    assert.equal(toggleStatus(resolved, "L101")[0].status, "Open");
});

test("uses all priorities by default and includes resolved High tickets", () => {
    const all = initialTickets();
    assert.equal(filterTickets(all, "", "").length, 6);
    const high = filterTickets(all, "", "", "High");
    assert.deepEqual(high.map(ticket => ticket.id), ["L101", "L103", "L105"]);
    const restored = filterTickets(all, "", "", "");
    assert.equal(restored.length, 6);
    assert.deepEqual(restored.map(ticket => ticket.id), all.map(ticket => ticket.id));
});

test("combines priority, category, and text search filters", () => {
    assert.deepEqual(filterTickets(initialTickets(), "Network", "Wi-Fi", "High").map(ticket => ticket.id), ["L103"]);
    assert.deepEqual(filterTickets(initialTickets(), "Network", "Wi-Fi", "Low"), []);
});

test("open High count excludes resolved High tickets and ignores filters", () => {
    const tickets = initialTickets();
    const high = filterTickets(tickets, "", "", "High");
    assert.equal(high.length, 3);
    assert.equal(summarize(tickets).openHigh, 2);
});

test("open High count recalculates after creation, resolution, and reopening", () => {
    const created = createTicket(initialTickets(), { title: "Mouse broken", location: "Lab B", category: "Computers", priority: "High" });
    assert.equal(summarize(created).openHigh, 3);
    const resolved = toggleStatus(created, "L107");
    assert.equal(summarize(resolved).openHigh, 2);
    const reopened = toggleStatus(resolved, "L107");
    assert.equal(summarize(reopened).openHigh, 3);
});
