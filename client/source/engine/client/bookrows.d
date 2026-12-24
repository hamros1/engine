/// The rows of the spellbook: where each ability stands, what else it does, and what sets up what where no rule says so. Ours.
module engine.client.bookrows;

import engine.client.looks : Looks;
import engine.core.flags : Flags;
import engine.core.table : Key, MaxLength, Numbered, Ref, Table;
import engine.game.defs : ClassId, SpellDef, SpellId;
import engine.game.rules : Rules;
import std.algorithm : any, count;
import std.conv : text;
import std.exception : enforce;
import std.traits : EnumMembers;

/// In the order of the headings. always: what works by itself, which no row says because the rules do.
enum Category : ubyte { none, attack, burst, control, defence, movement, healing, always }

@Table("spell_categories") struct SpellCategoryDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    Category category;              /// its main job
    Flags!Category also;            /// what else it does. What its forms do is not repeated
}

@Table("spell_combos") struct SpellComboDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId first;
    @Ref!SpellDef SpellId then;
}

@Table("category_looks") struct CategoryLookDef
{
    @Key @Numbered uint id;
    Category category;
    @MaxLength(24) string title;
    @MaxLength(60) string question;     /// beside the title
    @MaxLength(80) string sign;         /// the picture. Without one there is no sign
    @MaxLength(80) string also;         /// what the sign means beside an ability of another category, after its title
}

/// So many signs have a place beside an ability.
enum size_t mostSigns = 3;

struct BookRows
{
    const(SpellCategoryDef)[] categories;
    const(SpellComboDef)[] combos;
    const(CategoryLookDef)[] looks;

@safe:

    /// Null for a passive, and for what no player has.
    const(SpellCategoryDef)* of(SpellId spell) const return
    {
        foreach (i, ref row; categories)
            if (row.spell == spell)
                return &categories[i];
        return null;
    }

    ref const(CategoryLookDef) look(Category category) const return
    {
        foreach (i, ref row; looks)
            if (row.category == category)
                return looks[i];
        throw new Exception(text("there is no row in category_looks for ", category));
    }
}

/// Every ability that a player can have, and every form of it, stands somewhere. What only creatures use does not.
void checkBook(const Rules rules, const Looks looks) @safe
{
    const book = looks.book;
    void check(SpellId id)
    {
        const look = looks.spell(id);
        if (!look || rules.isPassive(id))
            return;
        const row = book.of(id);
        enforce(row && row.category != Category.none && row.category != Category.always, text(look.title, " (", id.value, ") has no category in spell_categories"));
        enforce(!row.also.has(row.category) && !row.also.has(Category.none) && !row.also.has(Category.always), text("spell_categories: ", look.title, " cannot also be that"));
    }
    void checkButton(SpellId id)
    {
        check(id);
        bool[Category] jobs;            // of the ability and of all that its button can become
        void add(SpellId whose)
        {
            if (const row = book.of(whose))
                foreach (category; EnumMembers!Category)
                    if (row.category == category || row.also.has(category))
                        jobs[category] = true;
        }
        add(id);
        foreach (ref form; rules.tables.spells)
            if (form.formOf == id)
            {
                check(form.id);
                add(form.id);
            }
        enforce(jobs.length <= 1 + mostSigns, text("spell_categories: ", id.value, " with its forms does ", jobs.length - 1, " other things, and there is room for ", mostSigns, " signs"));
    }
    bool isPlayed(ClassId class_) => !rules.tables.creatures.any!((ref const row) => row.class_ == class_);
    foreach (ref row; rules.tables.classSpells)
        if (isPlayed(row.class_))
            checkButton(row.spell);
    foreach (ref row; rules.tables.talents)
        checkButton(row.spell);
    foreach (ref row; book.categories)
    {
        enforce(!rules.isPassive(row.spell), text("spell_categories: ", row.spell.value, " is a passive, and always active"));
        enforce(book.categories.count!((ref const other) => other.spell == row.spell) == 1, text("two rows in spell_categories for ", row.spell.value));
    }
    foreach (ref row; book.combos)
        enforce(book.of(row.first) && book.of(row.then) && row.first != row.then, "spell_combos needs two abilities with a category");
    foreach (category; EnumMembers!Category[1 .. $])
        book.look(category);
}
