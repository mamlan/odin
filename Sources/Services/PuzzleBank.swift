import Foundation

// Starter bank of 30 original puzzles — extend by appending more entries with sequential ids.
// PuzzleStore picks one per calendar day by indexing into this array with a date-seeded offset,
// so every user sees the same puzzle on a given day with no backend involved.
enum PuzzleBank {
    static let all: [Puzzle] = [
        Puzzle(id: 1, prompt: "The more you take from me, the bigger I get. What am I?", answer: "hole", hint: "Think about digging."),
        Puzzle(id: 2, prompt: "I speak without a mouth and hear without ears. I have no body, but I come alive with the wind. What am I?", answer: "echo", hint: "Shout in a canyon and listen."),
        Puzzle(id: 3, prompt: "A farmer has 17 sheep. All but 9 wander off. How many are left?", answer: "9", hint: "Read 'all but 9' literally."),
        Puzzle(id: 4, prompt: "What has keys but no locks, space but no room, and you can enter but not go inside?", answer: "keyboard", hint: "You're probably touching one right now."),
        Puzzle(id: 5, prompt: "I get smaller every time I take a bath. What am I?", answer: "soap", hint: "Bathroom item that shrinks with use."),
        Puzzle(id: 6, prompt: "If you have three apples and you take away two, how many do you have?", answer: "2", hint: "Whoever took them now holds them."),
        Puzzle(id: 7, prompt: "What can travel around the world while staying in a corner?", answer: "stamp", hint: "Found on the corner of an envelope."),
        Puzzle(id: 8, prompt: "A man is looking at a photo. Someone asks who it is. He says, 'Brothers and sisters I have none, but that man's father is my father's son.' Who is in the photo?", answer: "his son", hint: "'My father's son' with no siblings means..."),
        Puzzle(id: 9, prompt: "What has a neck but no head?", answer: "bottle", hint: "You might pour from it."),
        Puzzle(id: 10, prompt: "Two coins add up to 30 cents. One of them is not a nickel. What are the two coins?", answer: "quarter and nickel", hint: "Only ONE of them is not a nickel — the other still can be."),
        Puzzle(id: 11, prompt: "What gets wetter the more it dries?", answer: "towel", hint: "You reach for it after a shower."),
        Puzzle(id: 12, prompt: "I have cities, but no houses. I have mountains, but no trees. I have water, but no fish. What am I?", answer: "map", hint: "You'd unfold this to plan a trip."),
        Puzzle(id: 13, prompt: "A clock shows 3:15. What is the angle between the hour and minute hands, to the nearest degree?", answer: "7", hint: "The hour hand has crept past the 3 by a quarter of the way to 4."),
        Puzzle(id: 14, prompt: "What word becomes shorter when you add two letters to it?", answer: "short", hint: "Add 'er' to it."),
        Puzzle(id: 15, prompt: "Forward I am heavy, backward I am not. What word am I?", answer: "ton", hint: "Spell it backward."),
        Puzzle(id: 16, prompt: "I am not alive, but I grow. I don't have lungs, but I need air. What am I?", answer: "fire", hint: "It needs oxygen to keep burning."),
        Puzzle(id: 17, prompt: "You see a boat filled with people, yet there isn't a single person on board. How?", answer: "they are all married", hint: "Think about the word 'single' differently."),
        Puzzle(id: 18, prompt: "What has one eye but cannot see?", answer: "needle", hint: "You thread it with string."),
        Puzzle(id: 19, prompt: "A rooster lays an egg on the very peak of a barn roof. Which side does it roll down?", answer: "neither, roosters do not lay eggs", hint: "Reconsider who's laying the egg."),
        Puzzle(id: 20, prompt: "If two's company and three's a crowd, what are four and five?", answer: "nine", hint: "Just add the two numbers."),
        Puzzle(id: 21, prompt: "The person who makes it, sells it. The person who buys it never uses it. The person who uses it never knows it. What is it?", answer: "coffin", hint: "Think about the final item someone is placed in."),
        Puzzle(id: 22, prompt: "What five-letter word becomes shorter when you add a letter to it?", answer: "short", hint: "Same trick as before — think 'er'."),
        Puzzle(id: 23, prompt: "How many months have 28 days?", answer: "12", hint: "Every month has at least 28 days."),
        Puzzle(id: 24, prompt: "What can you catch but not throw?", answer: "a cold", hint: "It's an illness, not an object."),
        Puzzle(id: 25, prompt: "A woman shoots her husband, holds him underwater for five minutes, then hangs him. Five minutes later they enjoy dinner. How?", answer: "she took a photo", hint: "Think photography, not violence."),
        Puzzle(id: 26, prompt: "What begins with T, ends with T, and has T in it?", answer: "teapot", hint: "Something you might brew tea in."),
        Puzzle(id: 27, prompt: "There are 3 boxes: one has only apples, one has only oranges, one has both. All three are labeled wrong. You may draw one fruit from one box without looking inside. Which box do you draw from to correctly relabel all three?", answer: "the box labeled both", hint: "Whatever you draw from that box is actually all of that type."),
        Puzzle(id: 28, prompt: "What is so fragile that saying its name breaks it?", answer: "silence", hint: "Speaking at all ends it."),
        Puzzle(id: 29, prompt: "I am taken from a mine and shut up in a wooden case, from which I am never released, yet I am used by almost everyone. What am I?", answer: "pencil lead", hint: "Graphite, encased in wood."),
        Puzzle(id: 30, prompt: "A farmer needs to cross a river with a fox, a chicken, and a bag of grain, but the boat only fits one item at a time. Left alone, the fox eats the chicken, and the chicken eats the grain. What does the farmer bring across first?", answer: "chicken", hint: "Only the chicken causes trouble in both directions — get it out of the way first."),
    ]
}
