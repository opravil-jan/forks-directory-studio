// Test fixture for tools/i18n/CheckMessages.java (Apache License 2.0).
package org.demo.other;

import org.demo.rb.Messages;

public class Uses
{
    String text()
    {
        return Messages.getString( "Defined.Elsewhere" );
    }
}
